require('dotenv').config();
// Menandai pengukuran lama sebagai `removed` supaya tidak ikut Skor Nugas, lalu
// menghitung ulang skor tempat yang terdampak. Dipakai setelah v1.1: pengukuran
// sebelumnya mengukur kecepatan ke laptop (Wi-Fi lokal), bukan ke internet.
// Data tidak dihapus (tetap bisa diaudit). Laporan stopkontak/keramaian tidak disentuh.
//
//   cd backend
//   node scripts/retire-old-measurements.js                # dry-run: hanya menghitung
//   CONFIRM=yes node scripts/retire-old-measurements.js    # benar-benar menandai
//   BEFORE="2026-12-02 00:00:00" ...                       # opsional: hanya sebelum waktu ini
const pool = require('../db');
const { recomputePlaceScore } = require('../services/scoreUpdater');

(async () => {
  try {
    const before = process.env.BEFORE || null;
    const where = `moderation_status = 'active'${before ? ' AND measured_at < ?' : ''}`;
    const args = before ? [before] : [];

    const [[{ n }]] = await pool.query(`SELECT COUNT(*) AS n FROM measurements WHERE ${where}`, args);
    const [places] = await pool.query(
      `SELECT DISTINCT place_id FROM measurements WHERE ${where}`, args
    );
    console.log(`Pengukuran aktif yang cocok: ${n} (di ${places.length} tempat).`);

    if (process.env.CONFIRM !== 'yes') {
      console.log('Dry-run: tidak ada yang diubah. Jalankan ulang dengan CONFIRM=yes untuk menerapkan.');
      return;
    }
    await pool.query(
      `UPDATE measurements SET moderation_status = 'removed' WHERE ${where}`, args
    );
    for (const { place_id } of places) await recomputePlaceScore(place_id);
    console.log(`Selesai: ${n} pengukuran ditandai removed, skor ${places.length} tempat dihitung ulang.`);
  } catch (err) {
    console.error('Gagal:', err.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
})();
