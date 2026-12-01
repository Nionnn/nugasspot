require('dotenv').config();
// Membuat semua tabel dari db/schema.sql di database yang ditunjuk DB_* .
// Aman dijalankan ulang: schema memakai CREATE TABLE IF NOT EXISTS.
//
// Untuk database di Railway, isi DB_* lewat shell (nilai di shell menang atas .env):
//   DB_HOST=... DB_PORT=... DB_NAME=... DB_USER=... DB_PASSWORD=... node scripts/apply-schema.js
const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');

(async () => {
  const conn = await mysql.createConnection({
    host: process.env.DB_HOST,
    port: process.env.DB_PORT,
    database: process.env.DB_NAME,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    multipleStatements: true,
  });
  console.log(`Target: ${process.env.DB_HOST}:${process.env.DB_PORT}/${process.env.DB_NAME}`);
  const sql = fs.readFileSync(path.join(__dirname, '../db/schema.sql'), 'utf8');
  await conn.query(sql);
  const [rows] = await conn.query('SHOW TABLES');
  console.log('Tabel sekarang:', rows.map((r) => Object.values(r)[0]).join(', '));
  await conn.end();
})().catch((err) => {
  console.error('Gagal:', err.message);
  process.exit(1);
});
