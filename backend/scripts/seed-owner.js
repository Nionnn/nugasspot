require('dotenv').config();
// Membuat akun owner uji (password sama dengan akun admin uji) dan mereset
// status klaim untuk tempat uji, supaya test-owner.sh bisa diulang.
//   cd backend && PLACE_ID=1 node scripts/seed-owner.js
// Akun: owner@nugasspot.test (password sama dengan admin@nugasspot.test, hash disalinnya)
const pool = require('../db');

(async () => {
  const placeId = Number(process.env.PLACE_ID || 1);
  try {
    const [admin] = await pool.query(
      "SELECT password_hash FROM users WHERE email = 'admin@nugasspot.test'"
    );
    if (!admin[0]) throw new Error('Akun admin@nugasspot.test tidak ditemukan');
    await pool.query(
      `INSERT INTO users (name, email, password_hash, role)
       SELECT 'Owner Uji', 'owner@nugasspot.test', ?, 'owner' FROM DUAL
       WHERE NOT EXISTS (SELECT 1 FROM users WHERE email = 'owner@nugasspot.test')`,
      [admin[0].password_hash]
    );
    await pool.query('DELETE FROM place_claims WHERE place_id = ?', [placeId]);
    await pool.query('UPDATE places SET owner_id = NULL WHERE id = ?', [placeId]);
    console.log(`OK: owner@nugasspot.test siap, tempat ${placeId} direset (tanpa owner/klaim)`);
  } catch (err) {
    console.error('Gagal:', err.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
})();
