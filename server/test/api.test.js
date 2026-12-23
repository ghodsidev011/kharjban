// End-to-end API test for the Render server, backed by in-process Postgres (PGlite).
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { PGlite } from '@electric-sql/pglite';

const ADMIN_PASS = 'test-admin-pass-123';
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'kharjban-test-'));
const apkPath = path.join(tmpDir, 'kharjban-2.1.2.apk');
fs.writeFileSync(apkPath, 'FAKE-APK-CONTENT');

process.env.ADMIN_PASSWORD = ADMIN_PASS;
process.env.OTP_DEV_MODE = '1';
process.env.OTP_TEST_CODE = '123456';
process.env.OTP_RESEND_SECONDS = '15';
process.env.OTP_TTL_SECONDS = '120';
process.env.MELIPAYAMAK_API_KEY = '0';
process.env.MELIPAYAMAK_USERNAME = '0';
process.env.MELIPAYAMAK_FROM = '0';
process.env.MELIPAYAMAK_BODY_ID = '0';
process.env.APK_PATH = apkPath;

const { createServer } = await import('../src/server.js');

const pg = new PGlite();
const pool = {
  query: (text, params) => pg.query(text, params),
  connect: async () => ({ query: (text, params) => pg.query(text, params), release() {} }),
  end: async () => pg.close(),
};

const server = await createServer({ pool });
await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
const BASE = `http://127.0.0.1:${server.address().port}`;

async function call(method, p, { token, body, raw } = {}) {
  const headers = {};
  if (token) headers.authorization = `Bearer ${token}`;
  if (body !== undefined) headers['content-type'] = 'application/json';
  const res = await fetch(BASE + p, {
    method,
    headers,
    body: body !== undefined ? JSON.stringify(body) : raw,
    redirect: 'manual',
  });
  const text = await res.text();
  let data = null;
  try {
    data = JSON.parse(text);
  } catch {}
  return { status: res.status, text, data, headers: res.headers };
}

test.after(async () => {
  await new Promise((resolve) => server.close(resolve));
  await pool.end();
  fs.rmSync(tmpDir, { recursive: true, force: true });
});

test('health and static pages', async () => {
  let r = await call('GET', '/api/health');
  assert.equal(r.status, 200);
  assert.equal(r.data.ok, true);
  assert.equal(r.data.db, true);
  assert.equal(r.data.sms_configured, false);

  r = await call('GET', '/');
  assert.equal(r.status, 200);
  assert.match(r.text, /خرج‌بان/);
  assert.match(r.text, /kharjban-2\.1\.2\.apk/);
  assert.match(r.text, /privacy/);

  r = await call('GET', '/admin');
  assert.equal(r.status, 200);
  assert.match(r.text, /آمار کلی/);
  assert.match(r.text, /موجودی کلی/);
  assert.match(r.text, /deleteUser/);
  assert.doesNotMatch(r.text, /data-tab="tx"|loadTransactions|reportCats/);

  r = await call('GET', '/privacy');
  assert.equal(r.status, 200);
  assert.match(r.text, /سیاست حریم خصوصی/);

  r = await call('GET', '/icon.png');
  assert.equal(r.status, 200);
  assert.equal(r.headers.get('content-type'), 'image/png');

  r = await call('GET', '/screenshots/01_home_light.png');
  assert.equal(r.status, 200);

  r = await call('GET', '/../package.json');
  assert.equal(r.status, 404);
});

test('apk download', async () => {
  let r = await fetch(BASE + '/kharjban-2.1.2.apk', { method: 'HEAD' });
  assert.equal(r.status, 200);
  assert.equal(r.headers.get('content-type'), 'application/vnd.android.package-archive');
  assert.match(r.headers.get('content-disposition') || '', /kharjban-2\.1\.2\.apk/);
  assert.equal(r.headers.get('etag'), '"kharjban-2.1.2"');

  r = await call('GET', '/kharjban-2.1.2.apk');
  assert.equal(r.status, 200);
  assert.equal(r.text, 'FAKE-APK-CONTENT');

  r = await call('HEAD', '/kharjban-2.1.1.apk');
  assert.equal(r.status, 404);
});

test('user auth, data and backups', async () => {
  const PHONE = '09121234567';
  const PHONE_FA = '۰۹۱۲۱۲۳۴۵۶۷';

  let r = await call('POST', '/api/auth/request-otp', { body: { phone: '123' } });
  assert.equal(r.status, 400);
  assert.match(r.data.error, /معتبر نیست/);

  r = await call('POST', '/api/auth/request-otp', { body: { phone: PHONE_FA } });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.ok, true);
  assert.equal(r.data.test_mode, true);
  assert.equal(r.data.dev_code, '123456');
  assert.equal(r.data.phone, PHONE);

  r = await call('POST', '/api/auth/request-otp', { body: { phone: PHONE } });
  assert.equal(r.status, 429);

  r = await call('POST', '/api/auth/verify-otp', { body: { phone: PHONE, code: '000000' } });
  assert.equal(r.status, 400);
  assert.match(r.data.error, /اشتباه/);

  r = await call('POST', '/api/auth/verify-otp', { body: { phone: PHONE, code: '123456' } });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.ok, true);
  const token = r.data.token;
  assert.ok(token);
  assert.equal(r.data.user.phone, PHONE);
  assert.equal(r.data.user.is_new, true);

  r = await call('GET', '/api/me', { token });
  assert.equal(r.status, 200);
  assert.equal(r.data.user.phone, PHONE);

  r = await call('GET', '/api/me');
  assert.equal(r.status, 401);

  r = await call('GET', '/api/data', { token });
  assert.equal(r.status, 200);
  assert.deepEqual(r.data.accounts, []);
  assert.deepEqual(r.data.transactions, []);

  const NOW = '2026-12-20T10:00:00.000Z';
  const snapshot = {
    collections: {
      accounts: [{ id: 1, name: 'نقد', type: 'cash', initial_balance: 500000, note: null, created_at: NOW }],
      categories: [{ id: 1, name: 'خوراک', type: 'expense', parent_id: null, created_at: NOW }],
      transactions: [
        { id: 1, type: 'expense', amount: 50000, account_id: 1, category_id: 1, date: '2026-12-20', note: 'تست ناهار', created_at: NOW },
        { id: 2, type: 'income', amount: 200000, account_id: 1, category_id: 1, date: '2026-12-19', note: 'حقوق', created_at: NOW },
      ],
      budgets: [{ id: 1, category_id: 1, amount: 7000000, jy: 1405, jm: 9 }],
      debts: [{ id: 1, title: 'وام خودرو', type: 'payable', total_amount: 120000000, created_at: NOW }],
      debt_payments: [{ id: 1, debt_id: 1, amount: 10000000, date: '2026-12-01', created_at: NOW }],
      goals: [{ id: 1, title: 'سفر شمال', target_amount: 25000000, created_at: NOW }],
      goal_items: [{ id: 1, goal_id: 1, kind: 'gold', quantity: 10, unit_price: 3000000, created_at: NOW }],
      goal_contributions: [{ id: 1, goal_id: 1, amount: 8000000, date: '2026-11-01', created_at: NOW }],
      recurring: [{ id: 1, title: 'اجارهٔ خانه', type: 'expense', amount: 28500000, active: 1 }],
    },
    settings: { user_name: 'احسان', theme_mode: 'dark', lock_enabled: '1', pin_hash: 'hash-value' },
  };

  r = await call('PUT', '/api/data', { token, body: snapshot });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.ok, true);

  r = await call('GET', '/api/data', { token });
  assert.equal(r.status, 200);
  assert.equal(r.data.transactions.length, 2);
  assert.equal(r.data.transactions[0].note, 'تست ناهار');
  assert.equal(r.data.debts[0].title, 'وام خودرو');
  assert.equal(r.data.goal_items.length, 1);
  assert.equal(r.data.goal_items[0].kind, 'gold');
  assert.equal(r.data.goal_items[0].quantity, 10);
  assert.equal(r.data.goal_items[0].unit_price, 3000000);
  assert.equal(r.data.settings.theme_mode, 'dark');
  assert.equal(r.data.settings.pin_hash, 'hash-value');

  r = await call('POST', '/api/me/name', { token, body: { name: 'مریم' } });
  assert.equal(r.status, 200);
  assert.equal(r.data.user.name, 'مریم');

  // backup
  r = await call('POST', '/api/backup', { token, body: {} });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.ok, true);
  const backupId = r.data.backup.id;
  assert.equal(r.data.backup.transactions, 2);

  r = await call('GET', '/api/backups', { token });
  assert.equal(r.status, 200);
  assert.equal(r.data.backups.length, 1);
  assert.equal(r.data.backups[0].id, backupId);

  r = await call('GET', `/api/backups/${backupId}`, { token });
  assert.equal(r.status, 200);
  assert.match(r.text, /kharjban-backup/);
  assert.match(r.text, /تست ناهار/);
  assert.match(r.text, /goal_items/);
  const backupJson = r.text;

  // clear then restore
  const empty = { collections: Object.fromEntries(['accounts', 'categories', 'transactions', 'budgets', 'debts', 'debt_payments', 'goals', 'goal_contributions', 'recurring'].map((c) => [c, []])), settings: {} };
  await call('PUT', '/api/data', { token, body: empty });
  r = await call('GET', '/api/data', { token });
  assert.deepEqual(r.data.transactions, []);

  r = await call('POST', `/api/backups/${backupId}/restore`, { token, body: {} });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.transactions, 2);
  r = await call('GET', '/api/data', { token });
  assert.equal(r.data.transactions.length, 2);

  r = await call('POST', '/api/backup/restore', { token, raw: backupJson });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.ok, true);

  // second user is isolated
  const PHONE2 = '09350000001';
  r = await call('POST', '/api/auth/request-otp', { body: { phone: PHONE2 } });
  assert.equal(r.status, 200, r.text);
  r = await call('POST', '/api/auth/verify-otp', { body: { phone: PHONE2, code: r.data.dev_code } });
  assert.equal(r.status, 200, r.text);
  const token2 = r.data.token;
  r = await call('GET', '/api/data', { token: token2 });
  assert.deepEqual(r.data.accounts, []);
  r = await call('POST', '/api/auth/logout', { token: token2 });
  assert.equal(r.status, 200);
  r = await call('GET', '/api/me', { token: token2 });
  assert.equal(r.status, 401);

  // receipts are not stored on server
  r = await call('PUT', '/api/receipts/x.jpg', { token, raw: 'FAKE' });
  assert.equal(r.status, 404);
});

test('admin API and privacy rules', async () => {
  let r = await call('POST', '/api/admin/login', { body: { password: 'wrong' } });
  assert.equal(r.status, 401);
  assert.match(r.data.error, /اشتباه/);

  r = await call('POST', '/api/admin/login', { body: { password: ADMIN_PASS } });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.ok, true);
  const admin = r.data.token;

  r = await call('GET', '/api/admin/overview');
  assert.equal(r.status, 401);

  r = await call('GET', '/api/admin/overview', { token: admin });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.server.status, 'ok');
  assert.equal(r.data.server.sms_configured, false);
  assert.equal(r.data.server.otp_test_mode, true);
  assert.match(r.data.server.runtime, /^node /);
  assert.equal(r.data.stats.users, 2);
  assert.equal(r.data.stats.records.transactions, 2);
  assert.equal(r.data.stats.transactions.expense.count, 1);
  assert.equal(r.data.stats.transactions.expense.total, 50000);

  r = await call('GET', '/api/admin/users', { token: admin });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.users.length, 2);
  const u = r.data.users.find((x) => x.phone === '09121234567');
  assert.ok(u);
  assert.deepEqual(Object.keys(u).sort(), ['backup_count', 'balance', 'created_at', 'id', 'last_login_at', 'name', 'phone', 'tx_count'].sort());
  assert.equal(u.name, 'مریم');
  assert.equal(u.tx_count, 2);
  assert.equal(u.balance, 150000);
  assert.equal(u.backup_count, 1);
  assert.equal(typeof u.balance, 'number');
  assert.doesNotMatch(r.text, /تست ناهار|note|income|expense|card_number/);

  // search: name, partial phone, Persian digits
  r = await call('GET', '/api/admin/users?q=' + encodeURIComponent('مریم'), { token: admin });
  assert.equal(r.data.users.length, 1);
  assert.equal(r.data.users[0].phone, '09121234567');

  r = await call('GET', '/api/admin/users?q=0912', { token: admin });
  assert.equal(r.data.users.length, 1);

  r = await call('GET', '/api/admin/users?q=' + encodeURIComponent('۰۹۳۵'), { token: admin });
  assert.equal(r.data.users.length, 1);
  assert.equal(r.data.users[0].phone, '09350000001');

  r = await call('GET', '/api/admin/users?q=nobody-here', { token: admin });
  assert.equal(r.data.users.length, 0);

  // transactions endpoint is closed to admin
  r = await call('GET', '/api/admin/transactions?limit=500', { token: admin });
  assert.equal(r.status, 403);
  assert.match(r.data.error, /برای مدیر غیرفعال/);

  // reports: aggregate totals only, ignores user_id
  r = await call('GET', '/api/admin/reports', { token: admin });
  assert.equal(r.status, 200, r.text);
  assert.deepEqual(r.data.totals, {
    users: 2,
    transactions: 2,
    income: { count: 1, total: 200000 },
    expense: { count: 1, total: 50000 },
    transfer: { count: 0, total: 0 },
    balance: 150000,
  });
  assert.doesNotMatch(r.text, /per_user|top_categories|monthly|note|phone|مریم|تست ناهار/);

  r = await call('GET', '/api/admin/reports?user_id=1', { token: admin });
  assert.deepEqual(r.data.totals, {
    users: 2,
    transactions: 2,
    income: { count: 1, total: 200000 },
    expense: { count: 1, total: 50000 },
    transfer: { count: 0, total: 0 },
    balance: 150000,
  });

  // delete missing user
  r = await call('DELETE', '/api/admin/users/999999', { token: admin });
  assert.equal(r.status, 404);

  // delete first user: cascades and leaves the other user
  const adminUsers = (await call('GET', '/api/admin/users', { token: admin })).data.users;
  const target = adminUsers.find((x) => x.phone === '09121234567');
  r = await call('DELETE', `/api/admin/users/${target.id}`, { token: admin });
  assert.equal(r.status, 200, r.text);
  assert.equal(r.data.deleted.phone, '09121234567');

  r = await call('GET', '/api/admin/users', { token: admin });
  assert.equal(r.data.users.length, 1);
  assert.equal(r.data.users[0].phone, '09350000001');

  r = await call('GET', '/api/admin/reports', { token: admin });
  assert.equal(r.data.totals.users, 1);
  assert.equal(r.data.totals.transactions, 0);
  assert.equal(r.data.totals.balance, 0);

  r = await call('GET', '/api/admin/overview', { token: admin });
  assert.equal(r.data.stats.users, 1);
  assert.equal(r.data.stats.backups, 0);

  r = await call('DELETE', `/api/admin/users/${target.id}`, { token: admin });
  assert.equal(r.status, 404);

  r = await call('GET', `/api/admin/users/${target.id}`, { token: admin });
  assert.equal(r.status, 405);

  r = await call('GET', '/api/admin/nope', { token: admin });
  assert.equal(r.status, 404);

  // invalid admin token
  r = await call('GET', '/api/admin/users', { token: 'bad-token' });
  assert.equal(r.status, 401);
});
