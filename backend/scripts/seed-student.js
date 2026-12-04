require('dotenv').config();
// Membuat (atau mereset password) akun mahasiswa uji, mis. untuk database lokal
// yang baru dibuat. Di server online, cukup daftar lewat aplikasi.
//   cd backend && STUDENT_EMAIL=mahasiswa.postman@example.com STUDENT_PASSWORD=<min 8 karakter> \
//     node scripts/seed-student.js
const bcrypt = require('bcryptjs');
const pool = require('../db');

const email = (process.env.STUDENT_EMAIL || 'mahasiswa.postman@example.com').trim().toLowerCase();
const password = process.env.STUDENT_PASSWORD || '';
const name = process.env.STUDENT_NAME || 'Mahasiswa Uji';

if (password.length < 8) {
  console.error('Isi STUDENT_PASSWORD (minimal 8 karakter).');
  process.exit(1);
}

(async () => {
  const hash = await bcrypt.hash(password, 10);
  // Hanya menyentuh akun berperan mahasiswa; akun admin/owner tidak pernah diubah.
  const [existing] = await pool.query('SELECT role FROM users WHERE email = ?', [email]);
  if (existing[0] && existing[0].role !== 'student') {
    throw new Error(`Email ${email} sudah dipakai peran ${existing[0].role}; tidak diubah.`);
  }
  await pool.query(
    `INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, 'student') AS new
     ON DUPLICATE KEY UPDATE password_hash = new.password_hash`,
    [name, email, hash]
  );
  console.log('Akun mahasiswa uji siap:', email);
  await pool.end();
})().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
