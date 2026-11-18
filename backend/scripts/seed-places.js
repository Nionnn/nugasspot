// Isi data contoh tempat belajar. Aman dijalankan berulang (dilewati bila nama sudah ada).
// Jalankan dari folder backend:  node scripts/seed-places.js
// Koordinat hanya perkiraan pusat area di Surabaya. Ganti dengan data sebenarnya nanti.
require('dotenv').config();
const pool = require('../db');

const NOTE = 'Data contoh untuk pengembangan. Ganti dengan data tempat sebenarnya.';

const PLACES = [
  { name: 'Contoh Kafe Belajar Gubeng', address: 'Area Gubeng, Surabaya', lat: -7.2756, lng: 112.7494, open: '08:00', close: '22:00', status: 'verified' },
  { name: 'Contoh Ruang Baca Darmo', address: 'Area Darmo, Surabaya', lat: -7.2897, lng: 112.7348, open: '09:00', close: '21:00', status: 'verified' },
  { name: 'Contoh Perpustakaan Ketintang', address: 'Area Ketintang, Surabaya', lat: -7.3142, lng: 112.7258, open: '08:00', close: '16:00', status: 'verified' },
  { name: 'Contoh Kafe Sukolilo', address: 'Area Sukolilo, Surabaya', lat: -7.2819, lng: 112.7949, open: '10:00', close: '23:00', status: 'verified' },
  { name: 'Contoh Coworking Tunjungan', address: 'Area Tunjungan, Surabaya', lat: -7.2616, lng: 112.7388, open: '08:00', close: '20:00', status: 'verified' },
  { name: 'Contoh Kafe Rungkut (menunggu verifikasi)', address: 'Area Rungkut, Surabaya', lat: -7.3333, lng: 112.7683, open: null, close: null, status: 'pending' },
];

(async () => {
  try {
    const [admins] = await pool.query(
      "SELECT id FROM users WHERE role = 'admin' AND is_active = 1 ORDER BY id LIMIT 1"
    );
    if (!admins[0]) {
      console.error('Belum ada akun admin. Jalankan dulu: node scripts/seed-admin.js');
      process.exit(1);
    }
    const adminId = admins[0].id;
    let added = 0;
    for (const p of PLACES) {
      const [exists] = await pool.query('SELECT id FROM places WHERE name = ?', [p.name]);
      if (exists[0]) continue;
      await pool.query(
        `INSERT INTO places (name, address, description, latitude, longitude,
           open_time, close_time, verification_status, created_by)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [p.name, p.address, NOTE, p.lat, p.lng, p.open, p.close, p.status, adminId]
      );
      added++;
    }
    console.log(`Selesai. ${added} tempat ditambahkan, ${PLACES.length - added} sudah ada.`);
    process.exit(0);
  } catch (err) {
    console.error('Gagal:', err.message);
    process.exit(1);
  }
})();
