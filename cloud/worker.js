// خرج‌بان Cloud API — Worker for Freebuff Sites (D1 + R2).
// API for the Android app and admin panel API, online backups. Receipt photos stay on the phone.

const COLLECTIONS = [
  'accounts',
  'categories',
  'transactions',
  'budgets',
  'debts',
  'debt_payments',
  'debt_entries',
  'goals',
  'goal_items',
  'goal_contributions',
  'recurring',
];

// Collections that older backups always contain. Newer collections are optional in old backups.
const LEGACY_COLLECTIONS = [
  'accounts',
  'categories',
  'transactions',
  'budgets',
  'debts',
  'debt_payments',
  'goals',
  'goal_contributions',
  'recurring',
];

const MAX_SNAPSHOT_BYTES = 25 * 1024 * 1024;
const MAX_RECEIPT_BYTES = 8 * 1024 * 1024;
const SESSION_DAYS = 90;
const ADMIN_SESSION_HOURS = 12;

const encoder = new TextEncoder();

let schemaReady = null;

function ensureSchema(env) {
  if (!schemaReady) {
    schemaReady = (async () => {
      const stmts = [
        `CREATE TABLE IF NOT EXISTS users (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          phone TEXT NOT NULL UNIQUE,
          name TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL,
          last_login_at TEXT,
          data_updated_at TEXT
        )`,
        `CREATE TABLE IF NOT EXISTS otp_codes (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          phone TEXT NOT NULL,
          code TEXT NOT NULL,
          expires_at INTEGER NOT NULL,
          attempts INTEGER NOT NULL DEFAULT 0,
          used INTEGER NOT NULL DEFAULT 1,
          created_at INTEGER NOT NULL
        )`,
        `CREATE INDEX IF NOT EXISTS idx_otp_phone ON otp_codes(phone, id)`,
        `CREATE TABLE IF NOT EXISTS sessions (
          token_hash TEXT PRIMARY KEY,
          user_id INTEGER NOT NULL,
          created_at INTEGER NOT NULL,
          expires_at INTEGER NOT NULL
        )`,
        `CREATE TABLE IF NOT EXISTS admin_sessions (
          token_hash TEXT PRIMARY KEY,
          created_at INTEGER NOT NULL,
          expires_at INTEGER NOT NULL
        )`,
        `CREATE TABLE IF NOT EXISTS user_data (
          user_id INTEGER NOT NULL,
          collection TEXT NOT NULL,
          row_id INTEGER NOT NULL,
          data TEXT NOT NULL,
          PRIMARY KEY (user_id, collection, row_id)
        )`,
        `CREATE INDEX IF NOT EXISTS idx_ud_collection ON user_data(collection)`,
        `CREATE TABLE IF NOT EXISTS backups (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER NOT NULL,
          created_at TEXT NOT NULL,
          size INTEGER NOT NULL,
          transactions INTEGER NOT NULL DEFAULT 0,
          data TEXT NOT NULL
        )`,
        `CREATE INDEX IF NOT EXISTS idx_backups_user ON backups(user_id, id)`,
      ];
      if (env.DB.batch) {
        await env.DB.batch(stmts.map((sql) => env.DB.prepare(sql)));
      } else {
        for (const sql of stmts) await env.DB.prepare(sql).run();
      }
    })();
    schemaReady.catch(() => {
      schemaReady = null;
    });
  }
  return schemaReady;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function json(data, status = 200, extraHeaders = {}) {
  const headers = new Headers({
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
    'access-control-allow-origin': '*',
    'access-control-allow-headers': 'authorization, content-type',
    'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
    ...extraHeaders,
  });
  return new Response(JSON.stringify(data), { status, headers });
}

function fail(message, status = 400, extra = {}) {
  return json({ ok: false, error: message, ...extra }, status);
}

function toLatinDigits(s) {
  return String(s ?? '')
    .replace(/[۰-۹]/g, (d) => String('۰۱۲۳۴۵۶۷۸۹'.indexOf(d)))
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)));
}

function normalizePhone(raw) {
  let p = toLatinDigits(raw).replace(/[\s\-()]/g, '');
  if (p.startsWith('+98')) p = '0' + p.slice(3);
  else if (p.startsWith('0098')) p = '0' + p.slice(4);
  else if (p.startsWith('98') && p.length === 12) p = '0' + p.slice(2);
  else if (p.startsWith('9') && p.length === 10) p = '0' + p;
  return /^09\d{9}$/.test(p) ? p : null;
}

function randomHex(bytes = 32) {
  const buf = new Uint8Array(bytes);
  crypto.getRandomValues(buf);
  return Array.from(buf, (b) => b.toString(16).padStart(2, '0')).join('');
}

function randomCode() {
  const buf = new Uint32Array(1);
  crypto.getRandomValues(buf);
  return String(100000 + (buf[0] % 900000));
}

async function sha256Hex(text) {
  const digest = await crypto.subtle.digest('SHA-256', encoder.encode(text));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, '0')).join('');
}

function safeEqual(a, b) {
  const x = encoder.encode(String(a));
  const y = encoder.encode(String(b));
  if (x.length !== y.length) return false;
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

function nowIso() {
  return new Date().toISOString();
}

function bearer(request) {
  const h = request.headers.get('authorization') || '';
  const m = /^Bearer\s+(.+)$/i.exec(h.trim());
  return m ? m[1].trim() : null;
}

async function readJson(request, maxBytes = 1024 * 1024) {
  const text = await request.text();
  if (text.length > maxBytes) throw new HttpError('حجم درخواست بیش از حد مجاز است.', 413);
  if (!text) return {};
  try {
    const v = JSON.parse(text);
    if (v === null || typeof v !== 'object' || Array.isArray(v)) {
      throw new Error('not object');
    }
    return v;
  } catch {
    throw new HttpError('بدنهٔ درخواست JSON معتبر نیست.', 400);
  }
}

class HttpError extends Error {
  constructor(message, status = 400, extra = {}) {
    super(message);
    this.status = status;
    this.extra = extra;
  }
}

// ---------------------------------------------------------------------------
// SMS (MelliPayamak)
// ---------------------------------------------------------------------------

function smsVal(env, key) {
  const v = String(env[key] ?? '').trim();
  // مقدار «0» یعنی این تنظیم عمداً خاموش است.
  return v && v !== '0' ? v : '';
}

function smsConfigured(env) {
  const key = smsVal(env, 'MELIPAYAMAK_API_KEY');
  if (!key) return null;
  // قالب (پترن) ملی پیامک: نام کاربری پنل + کلید API + شناسهٔ قالب
  if (smsVal(env, 'MELIPAYAMAK_BODY_ID') && (smsVal(env, 'MELIPAYAMAK_USERNAME') || smsVal(env, 'MELIPAYAMAK_FROM'))) return 'pattern';
  // ارسال ساده با خط اختصاصی و کلید API
  if (smsVal(env, 'MELIPAYAMAK_FROM')) return 'simple';
  return null;
}

// اگر سرویس پیامک دیر جواب بدهد، درخواست نباید تا تایم‌اوت سکو معلق بماند؛
// بعد از ۸ ثانیه قطع می‌شود تا کاربر پیام خطای روشن بگیرد و دوباره تلاش کند.
const SMS_FETCH_TIMEOUT_MS = 8000;

async function fetchSms(url, options) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), SMS_FETCH_TIMEOUT_MS);
  try {
    return await fetch(url, { ...options, signal: controller.signal });
  } catch (e) {
    if (e && e.name === 'AbortError') {
      throw new HttpError('سرویس پیامک دیر پاسخ داد. چند لحظه بعد دوباره تلاش کنید.', 502);
    }
    throw new HttpError('ارتباط با سرویس پیامک ممکن نشد. دوباره تلاش کنید.', 502);
  } finally {
    clearTimeout(timer);
  }
}

async function sendSms(env, phone, code) {
  const mode = smsConfigured(env);
  const template = env.OTP_TEXT || 'کد ورود شما به خرج‌بان: {code}';
  const text = template.replaceAll('{code}', code);
  if (mode === 'pattern') {
    // REST ملی پیامک: POST https://rest.payamak-panel.com/api/SendSMS/BaseServiceNumber
    const form = new URLSearchParams();
    form.set('username', env.MELIPAYAMAK_USERNAME || env.MELIPAYAMAK_FROM);
    form.set('password', env.MELIPAYAMAK_API_KEY);
    form.set('text', String(code));
    form.set('to', phone);
    form.set('bodyId', String(env.MELIPAYAMAK_BODY_ID));
    const res = await fetchSms('https://rest.payamak-panel.com/api/SendSMS/BaseServiceNumber', {
      method: 'POST',
      headers: { 'content-type': 'application/x-www-form-urlencoded; charset=UTF-8', accept: 'application/json' },
      body: form.toString(),
    });
    const body = await res.text();
    let parsed = null;
    try {
      parsed = JSON.parse(body);
    } catch {}
    if (res.ok && parsed && Number(parsed.RetStatus) === 1 && parsed.Value != null && String(parsed.Value).trim() !== '') {
      return { provider: 'melipayamak', mode, rec_id: String(parsed.Value).trim() };
    }
    const detail = parsed
      ? `RetStatus=${parsed.RetStatus ?? ''} ${parsed.StrRetStatus || ''} Value=${parsed.Value ?? ''}`.trim()
      : String(body || '').slice(0, 200);
    throw new HttpError(`ارسال پیامک ناموفق بود: ${detail || 'پاسخ نامعتبر'} (HTTP ${res.status})`, 502);
  }
  if (mode === 'simple') {
    const url = `https://console.melipayamak.com/api/send/simple/${encodeURIComponent(env.MELIPAYAMAK_API_KEY)}`;
    const res = await fetchSms(url, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ from: env.MELIPAYAMAK_FROM, to: phone, text }),
    });
    const body = await res.text();
    let ok = false;
    try {
      const parsed = JSON.parse(body);
      ok = res.ok && parsed != null && (parsed.recId != null || parsed.RecId != null || parsed.value != null || parsed.StrRetStatus === 'Ok');
    } catch {
      ok = res.ok && /^\s*\d+\s*$/.test(body);
    }
    if (!ok) throw new HttpError(`ارسال پیامک ناموفق بود: ${String(body || '').slice(0, 200) || 'پاسخ نامعتبر'} (HTTP ${res.status})`, 502);
    return { provider: 'melipayamak', mode };
  }
  return null;
}

// ---------------------------------------------------------------------------
// Auth
// ---------------------------------------------------------------------------

async function authUser(request, env) {
  const token = bearer(request);
  if (!token) return null;
  const hash = await sha256Hex(token);
  const row = await env.DB.prepare(
    `SELECT u.id, u.phone, u.name, u.created_at, u.last_login_at, u.data_updated_at, s.expires_at
       FROM sessions s JOIN users u ON u.id = s.user_id
      WHERE s.token_hash = ?`,
  )
    .bind(hash)
    .first();
  if (!row) return null;
  const now = Date.now();
  if (Number(row.expires_at) < now) {
    await env.DB.prepare(`DELETE FROM sessions WHERE token_hash = ?`).bind(hash).run();
    return null;
  }
  return { id: row.id, phone: row.phone, name: row.name, created_at: row.created_at, last_login_at: row.last_login_at, data_updated_at: row.data_updated_at, tokenHash: hash };
}

async function authAdmin(request, env) {
  const token = bearer(request);
  if (!token) return false;
  const hash = await sha256Hex(token);
  const row = await env.DB.prepare(`SELECT expires_at FROM admin_sessions WHERE token_hash = ?`).bind(hash).first();
  if (!row) return false;
  if (Number(row.expires_at) < Date.now()) {
    await env.DB.prepare(`DELETE FROM admin_sessions WHERE token_hash = ?`).bind(hash).run();
    return false;
  }
  return true;
}

async function requestOtp(request, env) {
  const body = await readJson(request);
  const phone = normalizePhone(body.phone);
  if (!phone) throw new HttpError('شمارهٔ موبایل معتبر نیست. نمونه: ۰۹۱۲۳۴۵۶۷۸۹', 400);

  const now = Date.now();
  const resendSeconds = Math.max(15, Number(env.OTP_RESEND_SECONDS || 60));
  const ttlSeconds = Math.max(60, Number(env.OTP_TTL_SECONDS || 300));
  const last = await env.DB.prepare(`SELECT created_at FROM otp_codes WHERE phone = ? ORDER BY id DESC LIMIT 1`).bind(phone).first();
  if (last && now - Number(last.created_at) < resendSeconds * 1000) {
    const wait = Math.ceil((resendSeconds * 1000 - (now - Number(last.created_at))) / 1000);
    throw new HttpError(`کمی صبر کنید و دوباره تلاش کنید (${wait} ثانیه).`, 429, { retry_after: wait });
  }
  const hourAgo = now - 3600 * 1000;
  const countRow = await env.DB.prepare(`SELECT COUNT(*) AS c FROM otp_codes WHERE phone = ? AND created_at > ?`).bind(phone, hourAgo).first();
  if (countRow && Number(countRow.c) >= 10) {
    throw new HttpError('تعداد درخواست‌های کد بیش از حد مجاز است. یک ساعت دیگر تلاش کنید.', 429);
  }

  const configured = smsConfigured(env);
  let code;
  let devMode = false;
  if (!configured) {
    if (env.OTP_DEV_MODE === '1') {
      devMode = true;
      code = /^\d{6}$/.test(env.OTP_TEST_CODE || '') ? env.OTP_TEST_CODE : '123456';
    } else {
      throw new HttpError('سرویس پیامک هنوز پیکربندی نشده است. لطفاً بعداً تلاش کنید.', 503);
    }
  } else {
    code = randomCode();
  }

  if (configured) {
    try {
      await sendSms(env, phone, code);
    } catch (e) {
      if (e instanceof HttpError) throw e;
      throw new HttpError('ارتباط با سرویس پیامک ممکن نشد. دوباره تلاش کنید.', 502);
    }
  }

  await env.DB.prepare(`UPDATE otp_codes SET used = 1 WHERE phone = ? AND used = 0`).bind(phone).run();
  await env.DB.prepare(`INSERT INTO otp_codes (phone, code, expires_at, attempts, used, created_at) VALUES (?, ?, ?, 0, 0, ?)`)
    .bind(phone, code, now + ttlSeconds * 1000, now)
    .run();

  const out = { ok: true, phone, resend_in: resendSeconds, expires_in: ttlSeconds, sms_configured: !!configured };
  if (devMode) {
    out.test_mode = true;
    out.dev_code = code;
  }
  return json(out);
}

async function verifyOtp(request, env) {
  const body = await readJson(request);
  const phone = normalizePhone(body.phone);
  const code = toLatinDigits(body.code).replace(/\s/g, '');
  if (!phone) throw new HttpError('شمارهٔ موبایل معتبر نیست.', 400);
  if (!/^\d{4,8}$/.test(code)) throw new HttpError('کد تأیید را درست وارد کنید.', 400);

  const now = Date.now();
  const row = await env.DB.prepare(
    `SELECT id, code, expires_at, attempts FROM otp_codes WHERE phone = ? AND used = 0 ORDER BY id DESC LIMIT 1`,
  )
    .bind(phone)
    .first();
  if (!row) throw new HttpError('کدی برای این شماره ثبت نشده است. دوباره کد بگیرید.', 400);
  if (Number(row.attempts) >= 5) {
    await env.DB.prepare(`UPDATE otp_codes SET used = 1 WHERE id = ?`).bind(row.id).run();
    throw new HttpError('تعداد تلاش‌های اشتباه زیاد شد. کد جدید بگیرید.', 429);
  }
  if (Number(row.expires_at) < now) {
    await env.DB.prepare(`UPDATE otp_codes SET used = 1 WHERE id = ?`).bind(row.id).run();
    throw new HttpError('کد منقضی شده است. کد جدید بگیرید.', 400);
  }
  if (!safeEqual(String(row.code), code)) {
    await env.DB.prepare(`UPDATE otp_codes SET attempts = attempts + 1 WHERE id = ?`).bind(row.id).run();
    const left = 4 - Number(row.attempts);
    throw new HttpError(`کد اشتباه است. ${left > 0 ? `${left} تلاش دیگر باقی مانده است.` : 'کد جدید بگیرید.'}`, 400);
  }

  await env.DB.prepare(`UPDATE otp_codes SET used = 1 WHERE phone = ?`).bind(phone).run();

  let user = await env.DB.prepare(`SELECT * FROM users WHERE phone = ?`).bind(phone).first();
  const iso = nowIso();
  const isNew = !user;
  if (isNew) {
    await env.DB.prepare(`INSERT INTO users (phone, name, created_at, last_login_at) VALUES (?, '', ?, ?)`).bind(phone, iso, iso).run();
    user = await env.DB.prepare(`SELECT * FROM users WHERE phone = ?`).bind(phone).first();
  } else {
    await env.DB.prepare(`UPDATE users SET last_login_at = ? WHERE id = ?`).bind(iso, user.id).run();
  }

  const token = randomHex(32);
  const tokenHash = await sha256Hex(token);
  const expiresAt = now + SESSION_DAYS * 86400 * 1000;
  await env.DB.prepare(`INSERT INTO sessions (token_hash, user_id, created_at, expires_at) VALUES (?, ?, ?, ?)`)
    .bind(tokenHash, user.id, now, expiresAt)
    .run();

  return json({
    ok: true,
    token,
    user: { id: user.id, phone: user.phone, name: user.name, created_at: user.created_at, is_new: isNew },
  });
}

// ---------------------------------------------------------------------------
// User data
// ---------------------------------------------------------------------------

function parseSnapshot(collections, settings) {
  const out = {};
  for (const c of COLLECTIONS) out[c] = Array.isArray(collections?.[c]) ? collections[c] : [];
  out.settings = settings && typeof settings === 'object' && !Array.isArray(settings) ? settings : {};
  return out;
}

async function loadData(env, userId) {
  const rows = await env.DB.prepare(`SELECT collection, row_id, data FROM user_data WHERE user_id = ? ORDER BY collection, row_id`).bind(userId).all();
  const data = parseSnapshot({}, {});
  for (const row of rows.results || []) {
    if (row.collection === 'settings') {
      try {
        const s = JSON.parse(row.data);
        if (s && typeof s === 'object') data.settings = s;
      } catch {}
      continue;
    }
    if (!COLLECTIONS.includes(row.collection)) continue;
    try {
      data[row.collection].push(JSON.parse(row.data));
    } catch {}
  }
  return data;
}

function nextUpdatedAt(previous) {
  const now = Date.now();
  const prev = previous ? Date.parse(previous) : NaN;
  const ms = Number.isFinite(prev) && now <= prev ? prev + 1 : now;
  return new Date(ms).toISOString();
}

async function replaceData(env, userId, snapshot, previousUpdatedAt = null) {
  const updatedAt = nextUpdatedAt(previousUpdatedAt);
  const stmts = [env.DB.prepare(`DELETE FROM user_data WHERE user_id = ?`).bind(userId)];
  for (const collection of COLLECTIONS) {
    const rows = snapshot[collection] || [];
    let index = 0;
    for (const row of rows) {
      if (!row || typeof row !== 'object') continue;
      let rowId = Number(row.id);
      if (!Number.isFinite(rowId)) rowId = index + 1;
      index++;
      stmts.push(
        env.DB.prepare(`INSERT OR REPLACE INTO user_data (user_id, collection, row_id, data) VALUES (?, ?, ?, ?)`).bind(
          userId,
          collection,
          Math.trunc(rowId),
          JSON.stringify(row),
        ),
      );
    }
  }
  const settingsJson = JSON.stringify(snapshot.settings || {});
  stmts.push(env.DB.prepare(`INSERT OR REPLACE INTO user_data (user_id, collection, row_id, data) VALUES (?, 'settings', 0, ?)`).bind(userId, settingsJson));
  stmts.push(env.DB.prepare(`UPDATE users SET data_updated_at = ? WHERE id = ?`).bind(updatedAt, userId));
  // A single D1 batch runs as one SQL transaction: either every statement succeeds or nothing changes.
  await env.DB.batch(stmts);
  return updatedAt;
}

async function getData(request, env, user) {
  const data = await loadData(env, user.id);
  return json({ ok: true, updated_at: user.data_updated_at || null, ...data });
}

async function putData(request, env, user) {
  const raw = await request.text();
  if (raw.length > MAX_SNAPSHOT_BYTES) throw new HttpError('حجم داده‌ها بیش از حد مجاز است.', 413);
  let body;
  try {
    body = JSON.parse(raw);
  } catch {
    throw new HttpError('داده‌های ارسالی معتبر نیستند.', 400);
  }
  if (!body || typeof body !== 'object') throw new HttpError('داده‌های ارسالی معتبر نیستند.', 400);
  const snapshot = parseSnapshot(body.collections || body, body.settings);
  const current = user.data_updated_at || null;
  // New clients send base_updated_at so a stale phone cannot overwrite newer changes from another device.
  if (Object.prototype.hasOwnProperty.call(body, 'base_updated_at')) {
    const base = typeof body.base_updated_at === 'string' && body.base_updated_at ? body.base_updated_at : null;
    if (base !== current) {
      throw new HttpError('داده‌ها روی دستگاه دیگری تغییر کرده‌اند. صفحه تازه شد؛ دوباره تلاش کنید.', 409, { current_updated_at: current });
    }
  }
  const updatedAt = await replaceData(env, user.id, snapshot, current);
  return json({ ok: true, updated_at: updatedAt });
}

// ---------------------------------------------------------------------------
// Online backups
// ---------------------------------------------------------------------------

const BACKUP_FORMAT = 'kharjban-backup';
const BACKUP_SCHEMA_VERSION = 1;

function backupToJson(data) {
  return {
    format: BACKUP_FORMAT,
    schema_version: BACKUP_SCHEMA_VERSION,
    exported_at: nowIso(),
    accounts: data.accounts,
    categories: data.categories,
    transactions: data.transactions,
    budgets: data.budgets,
    debts: data.debts,
    debt_payments: data.debt_payments,
    debt_entries: data.debt_entries || [],
    goals: data.goals,
    goal_items: data.goal_items || [],
    goal_contributions: data.goal_contributions,
    recurring: data.recurring,
    settings: data.settings,
  };
}

function validateBackupObject(data) {
  if (!data || typeof data !== 'object' || data.format !== BACKUP_FORMAT) {
    throw new HttpError('این فایل، پشتیبان معتبر خرج‌بان نیست.', 400);
  }
  const version = data.schema_version;
  if (!Number.isInteger(version) || version > BACKUP_SCHEMA_VERSION) {
    throw new HttpError('نسخهٔ این پشتیبان با سرور سازگار نیست.', 400);
  }
  for (const c of LEGACY_COLLECTIONS) {
    if (!Array.isArray(data[c])) throw new HttpError('ساختار فایل پشتیبان ناقص است.', 400);
  }
  for (const c of COLLECTIONS) {
    if (data[c] !== undefined && !Array.isArray(data[c])) throw new HttpError('ساختار فایل پشتیبان ناقص است.', 400);
  }
}

async function createBackup(request, env, user) {
  const data = await loadData(env, user.id);
  const backup = backupToJson(data);
  const jsonText = JSON.stringify(backup);
  const created = nowIso();
  const res = await env.DB.prepare(
    `INSERT INTO backups (user_id, created_at, size, transactions, data) VALUES (?, ?, ?, ?, ?)`,
  )
    .bind(user.id, created, jsonText.length, data.transactions.length, jsonText)
    .run();
  // Keep at most the newest 20 backups per user.
  await env.DB.prepare(
    `DELETE FROM backups WHERE user_id = ? AND id NOT IN (SELECT id FROM backups WHERE user_id = ? ORDER BY id DESC LIMIT 20)`,
  )
    .bind(user.id, user.id)
    .run();
  const id = res.meta?.last_row_id;
  return json({ ok: true, backup: { id, created_at: created, size: jsonText.length, transactions: data.transactions.length } });
}

async function listBackups(request, env, user) {
  const rows = await env.DB.prepare(
    `SELECT id, created_at, size, transactions FROM backups WHERE user_id = ? ORDER BY id DESC LIMIT 20`,
  )
    .bind(user.id)
    .all();
  return json({ ok: true, backups: rows.results || [] });
}

async function downloadBackup(request, env, user, id) {
  const row = await env.DB.prepare(`SELECT id, created_at, data FROM backups WHERE id = ? AND user_id = ?`).bind(id, user.id).first();
  if (!row) throw new HttpError('پشتیبان پیدا نشد.', 404);
  return new Response(row.data, {
    status: 200,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'content-disposition': `attachment; filename="kharjban-backup-${row.id}.json"`,
      'cache-control': 'no-store',
      'access-control-allow-origin': '*',
    },
  });
}

async function restoreBackup(request, env, user, id) {
  const row = await env.DB.prepare(`SELECT id, data FROM backups WHERE id = ? AND user_id = ?`).bind(id, user.id).first();
  if (!row) throw new HttpError('پشتیبان پیدا نشد.', 404);
  const backup = JSON.parse(row.data);
  validateBackupObject(backup);
  await replaceData(env, user.id, parseSnapshot(backup, backup.settings), user.data_updated_at || null);
  return json({ ok: true, restored_from: row.id, transactions: backup.transactions.length });
}

async function restoreUploadedBackup(request, env, user) {
  const body = await readJson(request, MAX_SNAPSHOT_BYTES);
  validateBackupObject(body);
  await replaceData(env, user.id, parseSnapshot(body, body.settings), user.data_updated_at || null);
  return json({ ok: true, transactions: body.transactions.length });
}

// ---------------------------------------------------------------------------
// Admin
// ---------------------------------------------------------------------------

async function adminLogin(request, env) {
  const body = await readJson(request);
  const password = String(body.password || '');
  if (!env.ADMIN_PASSWORD) throw new HttpError('رمز ادمین روی سرور تنظیم نشده است.', 503);
  if (!safeEqual(await sha256Hex(password), await sha256Hex(env.ADMIN_PASSWORD))) {
    await new Promise((r) => setTimeout(r, 400));
    throw new HttpError('رمز ادمین اشتباه است.', 401);
  }
  const token = randomHex(32);
  const hash = await sha256Hex(token);
  const now = Date.now();
  await env.DB.prepare(`INSERT INTO admin_sessions (token_hash, created_at, expires_at) VALUES (?, ?, ?)`)
    .bind(hash, now, now + ADMIN_SESSION_HOURS * 3600 * 1000)
    .run();
  return json({ ok: true, token, expires_in: ADMIN_SESSION_HOURS * 3600 });
}

async function adminOverview(request, env) {
  const now = nowIso();
  const dayAgoMs = Date.now() - 86400 * 1000;
  const weekAgo = new Date(Date.now() - 7 * 86400 * 1000).toISOString();

  const q = async (sql, ...args) => (await env.DB.prepare(sql).bind(...args).first()) || {};
  const users = await q(`SELECT COUNT(*) AS c FROM users`);
  const newUsersWeek = await q(`SELECT COUNT(*) AS c FROM users WHERE created_at >= ?`, weekAgo);
  const activeSessions = await q(`SELECT COUNT(*) AS c FROM sessions WHERE expires_at > ?`, Date.now());
  const loginsDay = await q(`SELECT COUNT(*) AS c FROM users WHERE last_login_at >= ?`, new Date(dayAgoMs).toISOString());
  const records = await env.DB.prepare(`SELECT collection, COUNT(*) AS c FROM user_data GROUP BY collection`).all();
  const counts = {};
  for (const r of records.results || []) counts[r.collection] = Number(r.c);
  const totals = await env.DB.prepare(
    `SELECT COALESCE(json_extract(data, '$.type'), 'unknown') AS type, COUNT(*) AS c,
            COALESCE(SUM(CAST(json_extract(data, '$.amount') AS INTEGER)), 0) AS total
       FROM user_data WHERE collection = 'transactions' GROUP BY type`,
  ).all();
  const byType = {};
  for (const r of totals.results || []) {
    byType[r.type] = { count: Number(r.c), total: Number(r.total) };
  }
  const backups = await q(`SELECT COUNT(*) AS c FROM backups`);
  const lastActivity = await q(`SELECT MAX(data_updated_at) AS t FROM users`);
  return json({
    ok: true,
    server: {
      time: now,
      timezone: 'UTC',
      status: 'ok',
      sms_configured: !!smsConfigured(env),
      sms_provider: smsConfigured(env) ? 'melipayamak' : null,
      otp_test_mode: !smsConfigured(env) && env.OTP_DEV_MODE === '1',
      runtime: typeof navigator !== 'undefined' && navigator.userAgent ? navigator.userAgent : 'workerd',
    },
    stats: {
      users: Number(users.c || 0),
      new_users_7d: Number(newUsersWeek.c || 0),
      active_sessions: Number(activeSessions.c || 0),
      logins_24h: Number(loginsDay.c || 0),
      records: counts,
      transactions: byType,
      backups: Number(backups.c || 0),
      last_data_update: lastActivity.t || null,
    },
  });
}

async function adminUsers(request, env, url) {
  const search = (url.searchParams.get('q') || '').trim();
  const params = [];
  let where = '';
  if (search) {
    // جست‌وجو با نام یا شماره (کامل یا بخشی از شماره)، با ارقام فارسی یا لاتین.
    const digits = toLatinDigits(search).replace(/[\s\-()]/g, '');
    const phone = normalizePhone(digits);
    const phonePart = phone || digits.replace(/^(\+98|0098)/, '0');
    const nameFa = search.replace(/ي/g, 'ی').replace(/ك/g, 'ک');
    where = 'WHERE u.name LIKE ? OR REPLACE(REPLACE(u.name, \'ي\', \'ی\'), \'ك\', \'ک\') LIKE ? OR u.phone LIKE ?';
    params.push(`%${search}%`, `%${nameFa}%`, `%${phonePart}%`);
  }
  const sql = `
    SELECT u.id, u.phone, u.name, u.created_at, u.last_login_at,
      (SELECT COUNT(*) FROM user_data d WHERE d.user_id = u.id AND d.collection = 'transactions') AS tx_count,
      (SELECT COALESCE(SUM(CASE WHEN json_extract(d.data, '$.type') = 'income' THEN CAST(json_extract(d.data, '$.amount') AS INTEGER) WHEN json_extract(d.data, '$.type') = 'expense' THEN -CAST(json_extract(d.data, '$.amount') AS INTEGER) ELSE 0 END), 0) FROM user_data d WHERE d.user_id = u.id AND d.collection = 'transactions') AS balance,
      (SELECT COUNT(*) FROM backups b WHERE b.user_id = u.id) AS backup_count
    FROM users u ${where} ORDER BY u.id DESC LIMIT 200`;
  const rows = await env.DB.prepare(sql).bind(...params).all();
  return json({ ok: true, users: rows.results || [] });
}

async function adminDeleteUser(request, env, userId) {
  const id = Number(userId);
  if (!Number.isInteger(id) || id <= 0) throw new HttpError('شناسهٔ کاربر معتبر نیست.', 400);
  const user = await env.DB.prepare(`SELECT id, phone, name FROM users WHERE id = ?`).bind(id).first();
  if (!user) throw new HttpError('کاربر پیدا نشد.', 404);
  const stmts = [
    env.DB.prepare(`DELETE FROM user_data WHERE user_id = ?`).bind(id),
    env.DB.prepare(`DELETE FROM backups WHERE user_id = ?`).bind(id),
    env.DB.prepare(`DELETE FROM sessions WHERE user_id = ?`).bind(id),
    env.DB.prepare(`DELETE FROM otp_codes WHERE phone = ?`).bind(user.phone),
    env.DB.prepare(`DELETE FROM users WHERE id = ?`).bind(id),
  ];
  if (env.DB.batch) await env.DB.batch(stmts);
  else for (const s of stmts) await s.run();
  return json({ ok: true, deleted: { id: user.id, phone: user.phone, name: user.name } });
}

async function adminReports(request, env) {
  // فقط آمار کلی سرور؛ هیچ ریز تراکنش، دسته‌بندی یا گزارش کاربری برنمی‌گردد.
  const usersRow = await env.DB.prepare(`SELECT COUNT(*) AS c FROM users`).first();
  const txRows = await env.DB.prepare(
    `SELECT COALESCE(json_extract(data, '$.type'), 'unknown') AS type, COUNT(*) AS c,
            COALESCE(SUM(CAST(json_extract(data, '$.amount') AS INTEGER)), 0) AS total
       FROM user_data WHERE collection = 'transactions' GROUP BY type`,
  ).all();
  const byType = {};
  let txCount = 0;
  for (const r of txRows.results || []) {
    byType[r.type] = { count: Number(r.c), total: Number(r.total) };
    txCount += Number(r.c);
  }
  const income = byType.income?.total || 0;
  const expense = byType.expense?.total || 0;
  return json({
    ok: true,
    generated_at: nowIso(),
    totals: {
      users: Number(usersRow?.c || 0),
      transactions: txCount,
      income: { count: byType.income?.count || 0, total: income },
      expense: { count: byType.expense?.count || 0, total: expense },
      transfer: { count: byType.transfer?.count || 0, total: byType.transfer?.total || 0 },
      balance: income - expense,
    },
  });
}

// ---------------------------------------------------------------------------
// Router
// ---------------------------------------------------------------------------

function methodNotAllowed() {
  return fail('این متد پشتیبانی نمی‌شود.', 405);
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const path = url.pathname;
    const method = request.method.toUpperCase();

    try {
      if (method === 'OPTIONS') return new Response(null, { status: 204, headers: { 'access-control-allow-origin': '*', 'access-control-allow-headers': 'authorization, content-type', 'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS' } });

      // --- Static pages ---------------------------------------------------
      if (path === '/' || path === '/index.html') {
        if (method !== 'GET' && method !== 'HEAD') return methodNotAllowed();
        return env.ASSETS.fetch(request);
      }
      if (path === '/admin' || path === '/admin/' || path === '/admin.html') {
        if (method !== 'GET' && method !== 'HEAD') return methodNotAllowed();
        const assetUrl = new URL('/admin.html', url);
        return env.ASSETS.fetch(new Request(assetUrl.toString(), { method }));
      }
      if (path === '/privacy' || path === '/privacy/' || path === '/privacy.html') {
        if (method !== 'GET' && method !== 'HEAD') return methodNotAllowed();
        const assetUrl = new URL('/privacy.html', url);
        return env.ASSETS.fetch(new Request(assetUrl.toString(), { method }));
      }

      // APK is not served from this server. Download only from GitHub Releases.

      if (!path.startsWith('/api/')) {
        if (method !== 'GET' && method !== 'HEAD') return methodNotAllowed();
        return env.ASSETS.fetch(request);
      }

      await ensureSchema(env);

      // --- Public auth ----------------------------------------------------
      if (path === '/api/health') {
        if (method !== 'GET') return methodNotAllowed();
        const t = await env.DB.prepare(`SELECT 1 AS ok`).first();
        return json({ ok: true, db: t?.ok === 1, time: nowIso(), sms_configured: !!smsConfigured(env) });
      }
      if (path === '/api/auth/request-otp') {
        if (method !== 'POST') return methodNotAllowed();
        return await requestOtp(request, env);
      }
      if (path === '/api/auth/verify-otp') {
        if (method !== 'POST') return methodNotAllowed();
        return await verifyOtp(request, env);
      }

      // --- Admin ----------------------------------------------------------
      if (path === '/api/admin/login') {
        if (method !== 'POST') return methodNotAllowed();
        return await adminLogin(request, env);
      }
      if (path.startsWith('/api/admin/')) {
        if (!(await authAdmin(request, env))) return fail('ورود ادمین لازم است.', 401);
        if (path === '/api/admin/overview') {
          if (method !== 'GET') return methodNotAllowed();
          return await adminOverview(request, env);
        }
        if (path === '/api/admin/users') {
          if (method !== 'GET') return methodNotAllowed();
          return await adminUsers(request, env, url);
        }
        const adminUserMatch = /^\/api\/admin\/users\/(\d+)$/.exec(path);
        if (adminUserMatch) {
          if (method !== 'DELETE') return methodNotAllowed();
          return await adminDeleteUser(request, env, adminUserMatch[1]);
        }
        if (path === '/api/admin/transactions') {
          // ریز تراکنش‌ها دیگر در دسترس مدیر نیست.
          return fail('این بخش برای مدیر غیرفعال است.', 403);
        }
        if (path === '/api/admin/reports') {
          if (method !== 'GET') return methodNotAllowed();
          return await adminReports(request, env, url);
        }
        return fail('مسیر ادمین پیدا نشد.', 404);
      }

      // --- Authenticated user API ----------------------------------------
      const user = await authUser(request, env);
      if (!user) return fail('ابتدا وارد حساب شوید.', 401);

      if (path === '/api/me') {
        if (method !== 'GET') return methodNotAllowed();
        return json({
          ok: true,
          user: { id: user.id, phone: user.phone, name: user.name, created_at: user.created_at, last_login_at: user.last_login_at },
          data_updated_at: user.data_updated_at || null,
        });
      }
      if (path === '/api/me/name') {
        if (method !== 'POST' && method !== 'PUT') return methodNotAllowed();
        const body = await readJson(request);
        const raw = String(body.name ?? '').trim();
        if (raw.length > 40) throw new HttpError('نام نباید بیشتر از ۴۰ نویسه باشد.', 400);
        const name = raw.length > 0 ? raw : 'کاربر';
        await env.DB.prepare(`UPDATE users SET name = ? WHERE id = ?`).bind(name, user.id).run();
        return json({ ok: true, user: { id: user.id, phone: user.phone, name, created_at: user.created_at, last_login_at: user.last_login_at } });
      }
      if (path === '/api/auth/logout') {
        if (method !== 'POST') return methodNotAllowed();
        await env.DB.prepare(`DELETE FROM sessions WHERE token_hash = ?`).bind(user.tokenHash).run();
        return json({ ok: true });
      }
      if (path === '/api/data') {
        if (method === 'GET') return await getData(request, env, user);
        if (method === 'PUT') return await putData(request, env, user);
        return methodNotAllowed();
      }
      if (path === '/api/backup' || path === '/api/backups') {
        if (method === 'GET' && path === '/api/backups') return await listBackups(request, env, user);
        if (method === 'POST' && path === '/api/backup') return await createBackup(request, env, user);
        if (method === 'GET' && path === '/api/backup') {
          // Latest backup as a downloadable JSON file.
          const latest = await env.DB.prepare(`SELECT id FROM backups WHERE user_id = ? ORDER BY id DESC LIMIT 1`).bind(user.id).first();
          if (!latest) throw new HttpError('هنوز پشتیبانی ساخته نشده است.', 404);
          return await downloadBackup(request, env, user, latest.id);
        }
        return methodNotAllowed();
      }
      if (path === '/api/backup/restore') {
        if (method !== 'POST') return methodNotAllowed();
        return await restoreUploadedBackup(request, env, user);
      }
      const backupMatch = /^\/api\/backups?\/(\d+)(\/restore)?$/.exec(path);
      if (backupMatch) {
        const id = Number(backupMatch[1]);
        if (backupMatch[2]) {
          if (method !== 'POST') return methodNotAllowed();
          return await restoreBackup(request, env, user, id);
        }
        if (method !== 'GET') return methodNotAllowed();
        return await downloadBackup(request, env, user, id);
      }
      return fail('مسیر پیدا نشد.', 404);
    } catch (e) {
      if (e instanceof HttpError) return fail(e.message, e.status, e.extra);
      console.error('unhandled error', e && e.stack ? e.stack : e);
      return fail('خطای داخلی سرور. دوباره تلاش کنید.', 500);
    }
  },
};
