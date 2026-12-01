// Tes middleware autentikasi dan pembatasan login tanpa database sungguhan:
// modul ../db diganti stub supaya tes bisa jalan di mana saja (`npm test`).
const test = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');

process.env.JWT_SECRET = 'rahasia-khusus-tes';
process.env.LOGIN_FAIL_LIMIT = '3';

// Stub pool: baris pengguna diatur per tes lewat `db.users`.
const db = { users: {} };
const stub = {
  query: async (sql, params) => {
    if (/FROM users WHERE id = \?/.test(sql)) {
      const u = db.users[params[0]];
      return [u ? [u] : []];
    }
    return [[]]; // login: email tidak ditemukan
  },
};
const dbPath = require.resolve('../db');
require.cache[dbPath] = { id: dbPath, filename: dbPath, loaded: true, exports: stub };

const { authenticate, requireRole } = require('../middleware/auth');

function run(mw, headers = {}) {
  return new Promise((resolve) => {
    const req = { headers };
    const res = {
      statusCode: 200,
      status(c) { this.statusCode = c; return this; },
      json(b) { resolve({ status: this.statusCode, body: b, req }); },
    };
    mw(req, res, () => resolve({ status: 'next', req }));
  });
}
const tokenFor = (id, role = 'student', opts = {}) =>
  jwt.sign({ sub: String(id), role }, process.env.JWT_SECRET, opts);

test('tanpa token -> 401', async () => {
  const r = await run(authenticate);
  assert.equal(r.status, 401);
});

test('token rusak -> 401', async () => {
  const r = await run(authenticate, { authorization: 'Bearer abc.def.ghi' });
  assert.equal(r.status, 401);
});

test('token kedaluwarsa -> 401', async () => {
  const t = tokenFor(1, 'student', { expiresIn: -10 });
  const r = await run(authenticate, { authorization: `Bearer ${t}` });
  assert.equal(r.status, 401);
});

test('akun aktif diterima, peran diambil dari database (bukan dari token)', async () => {
  db.users[7] = { role: 'admin', is_active: 1 };
  const t = tokenFor(7, 'student'); // token lama masih bertuliskan student
  const r = await run(authenticate, { authorization: `Bearer ${t}` });
  assert.equal(r.status, 'next');
  assert.deepEqual(r.req.user, { id: 7, role: 'admin' });
});

test('akun dinonaktifkan -> 401 walau token masih berlaku', async () => {
  db.users[8] = { role: 'student', is_active: 0 };
  const r = await run(authenticate, { authorization: `Bearer ${tokenFor(8)}` });
  assert.equal(r.status, 401);
});

test('akun sudah tidak ada -> 401', async () => {
  const r = await run(authenticate, { authorization: `Bearer ${tokenFor(999)}` });
  assert.equal(r.status, 401);
});

test('requireRole menolak peran lain dengan 403', async () => {
  const r = await run(requireRole('admin'), {});
  assert.equal(r.status, 403);
  const req = { user: { id: 1, role: 'student' } };
  let code;
  requireRole('admin')(req, { status(c) { code = c; return this; }, json() {} }, () => {});
  assert.equal(code, 403);
});

test('login gagal berulang -> 429 setelah batas', async () => {
  const express = require('express');
  const app = express();
  app.use(express.json());
  app.use('/auth', require('../routes/auth'));
  const server = app.listen(0);
  const { port } = server.address();
  try {
    const codes = [];
    for (let i = 0; i < 5; i++) {
      const res = await fetch(`http://127.0.0.1:${port}/auth/login`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: 'x@y.com', password: 'salah-salah' }),
      });
      codes.push(res.status);
    }
    assert.deepEqual(codes, [401, 401, 401, 429, 429]);
  } finally {
    server.close();
  }
});
