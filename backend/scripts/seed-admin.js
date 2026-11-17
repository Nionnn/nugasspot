require('dotenv').config();
const bcrypt = require('bcryptjs');
const pool = require('../db');

const email = (process.env.ADMIN_EMAIL || '').trim().toLowerCase();
const password = process.env.ADMIN_PASSWORD || '';
const name = process.env.ADMIN_NAME || 'Admin NugasSpot';

if (!email || password.length < 8) {
  console.error('Isi ADMIN_EMAIL dan ADMIN_PASSWORD (minimal 8 karakter).');
  process.exit(1);
}

(async () => {
  const hash = await bcrypt.hash(password, 10);
  await pool.query(
    `INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, 'admin') AS new
     ON DUPLICATE KEY UPDATE password_hash = new.password_hash, role = 'admin'`,
    [name, email, hash]
  );
  console.log('Akun admin siap:', email);
  await pool.end();
})().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
