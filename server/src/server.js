// خرج‌بان — HTTP server for Render. Serves the API, admin panel, download page and APK.
import http from 'node:http';
import fs from 'node:fs';
import fsp from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import pg from 'pg';
import { createApp, ensureSchema } from './app.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, '..');
const publicDir = path.resolve(process.env.PUBLIC_DIR || path.join(rootDir, 'public'));
const apkPath = path.resolve(process.env.APK_PATH || path.join(publicDir, 'kharjban-2.1.2.apk'));
const PORT = Number(process.env.PORT || 3000);
const APK_ROUTES = { '/kharjban-2.1.2.apk': 'kharjban-2.1.2.apk' };

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.txt': 'text/plain; charset=utf-8',
  '.webp': 'image/webp',
};

function needsSsl(url) {
  if (!url) return false;
  if (/sslmode=(require|verify-ca|verify-full)/i.test(url)) return true;
  if (/[?&]ssl=true/i.test(url)) return true;
  return /neon\.tech|render\.com/i.test(url);
}

function createPool() {
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString) throw new Error('DATABASE_URL is not set');
  const options = { connectionString, max: Number(process.env.PG_POOL_MAX || 5) };
  if (needsSsl(connectionString)) options.ssl = { rejectUnauthorized: true };
  return new pg.Pool(options);
}

async function readBody(req) {
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  return Buffer.concat(chunks);
}

function sendJson(res, status, data) {
  const body = Buffer.from(JSON.stringify(data));
  res.writeHead(status, {
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'access-control-allow-origin': '*',
    'content-length': body.length,
  });
  res.end(res.req.method === 'HEAD' ? undefined : body);
}

function methodNotAllowed(res) {
  sendJson(res, 405, { ok: false, error: 'این متد پشتیبانی نمی‌شود.' });
}

async function serveFile(req, res, filePath, options = {}) {
  let stat;
  try {
    stat = await fsp.stat(filePath);
  } catch {
    sendJson(res, 404, { ok: false, error: 'فایل پیدا نشد.' });
    return;
  }
  if (!stat.isFile()) {
    sendJson(res, 404, { ok: false, error: 'فایل پیدا نشد.' });
    return;
  }
  const ext = path.extname(filePath).toLowerCase();
  const type = options.contentType || MIME[ext] || 'application/octet-stream';
  const headers = {
    'content-type': type,
    'content-length': stat.size,
    'cache-control': options.cacheControl || 'no-cache',
    'access-control-allow-origin': '*',
  };
  if (options.disposition) headers['content-disposition'] = options.disposition;
  if (options.etag) headers.etag = options.etag;
  res.writeHead(200, headers);
  if (req.method === 'HEAD') {
    res.end();
    return;
  }
  const stream = fs.createReadStream(filePath);
  stream.on('error', () => res.destroy());
  stream.pipe(res);
}

async function serveStatic(req, res, pathname) {
  if (req.method !== 'GET' && req.method !== 'HEAD') return methodNotAllowed(res);
  let rel;
  if (pathname === '/' || pathname === '/index.html') rel = 'index.html';
  else if (pathname === '/admin' || pathname === '/admin/' || pathname === '/admin.html') rel = 'admin.html';
  else if (pathname === '/privacy' || pathname === '/privacy/' || pathname === '/privacy.html') rel = 'privacy.html';
  else {
    let decoded;
    try {
      decoded = decodeURIComponent(pathname);
    } catch {
      decoded = pathname;
    }
    rel = decoded.replace(/^\/+/, '');
  }
  const target = path.resolve(publicDir, rel);
  if (target !== publicDir && !target.startsWith(publicDir + path.sep)) {
    sendJson(res, 404, { ok: false, error: 'فایل پیدا نشد.' });
    return;
  }
  return serveFile(req, res, target, { cacheControl: rel.endsWith('.html') ? 'no-cache' : 'public, max-age=3600' });
}

export async function createServer(options = {}) {
  const app = createApp({ pool: options.pool, env: process.env });
  if (options.pool) await ensureSchema(options.pool);
  const apkHttpEtag = options.apkHttpEtag || '"kharjban-2.1.2"';

  const server = http.createServer(async (req, res) => {
    try {
      const method = (req.method || 'GET').toUpperCase();
      const host = req.headers.host || 'localhost';
      const url = new URL(req.url || '/', `http://${host}`);
      const pathname = url.pathname;

      if (method === 'OPTIONS' && pathname.startsWith('/api/')) {
        res.writeHead(204, {
          'access-control-allow-origin': '*',
          'access-control-allow-headers': 'authorization, content-type',
          'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
        });
        res.end();
        return;
      }

      // --- APK download ---------------------------------------------------
      if (APK_ROUTES[pathname]) {
        if (method !== 'GET' && method !== 'HEAD') return methodNotAllowed(res);
        return await serveFile(req, res, apkPath, {
          contentType: 'application/vnd.android.package-archive',
          disposition: `attachment; filename="${APK_ROUTES[pathname]}"`,
          cacheControl: 'public, max-age=31536000, immutable',
          etag: apkHttpEtag,
        });
      }

      // --- API ------------------------------------------------------------
      if (pathname.startsWith('/api/')) {
        const headers = new Headers();
        for (const [k, v] of Object.entries(req.headers)) {
          if (v !== undefined) headers.set(k, Array.isArray(v) ? v.join(', ') : String(v));
        }
        const hasBody = method !== 'GET' && method !== 'HEAD';
        const body = hasBody ? await readBody(req) : undefined;
        const request = new Request(url.toString(), { method, headers, body });
        const response = await app.fetch(request);
        const outHeaders = {};
        response.headers.forEach((value, key) => {
          outHeaders[key] = value;
        });
        const payload = Buffer.from(await response.arrayBuffer());
        delete outHeaders['content-length'];
        outHeaders['content-length'] = payload.length;
        res.writeHead(response.status, outHeaders);
        res.end(method === 'HEAD' ? undefined : payload);
        return;
      }

      // --- Static pages and files ----------------------------------------
      return await serveStatic(req, res, pathname);
    } catch (e) {
      console.error('request failed', e && e.stack ? e.stack : e);
      if (!res.headersSent) sendJson(res, 500, { ok: false, error: 'خطای داخلی سرور. دوباره تلاش کنید.' });
      else res.destroy();
    }
  });

  return server;
}

async function main() {
  const pool = createPool();
  await ensureSchema(pool);
  const server = await createServer({ pool });
  server.listen(PORT, '0.0.0.0', () => {
    console.log(`kharjban server listening on 0.0.0.0:${PORT}`);
  });
  const shutdown = () => {
    server.close(() => pool.end().finally(() => process.exit(0)));
    setTimeout(() => process.exit(0), 5000).unref();
  };
  process.on('SIGTERM', shutdown);
  process.on('SIGINT', shutdown);
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  main().catch((e) => {
    console.error('fatal', e && e.stack ? e.stack : e);
    process.exit(1);
  });
}
