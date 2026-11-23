// Membaca data dari database, menghitung Skor Nugas (services/nugasScore.js),
// lalu menyimpan hasilnya ke tabel places.
const pool = require('../db');
const { computeNugasScore } = require('./nugasScore');

// Hanya pengukuran valid dan aktif; laporan valid (dalam radius) dan tidak dihapus moderator.
async function computeForPlace(placeId) {
  const [measurements] = await pool.query(
    `SELECT noise_score, internet_score, measured_at, is_simulated
     FROM measurements
     WHERE place_id = ? AND validation_status = 'valid' AND moderation_status = 'active'`,
    [placeId]
  );
  const [reports] = await pool.query(
    `SELECT type, value, reported_at
     FROM reports
     WHERE place_id = ? AND validation_status = 'valid' AND moderation_status = 'active'`,
    [placeId]
  );
  return computeNugasScore({ measurements, reports });
}

// Hitung ulang lalu simpan. Skor NULL bila sampel belum cukup.
async function recomputePlaceScore(placeId) {
  const r = await computeForPlace(placeId);
  await pool.query(
    `UPDATE places
     SET nugas_score = ?, score_sample_count = ?, score_updated_at = NOW()
     WHERE id = ?`,
    [r.score, r.sample_count, placeId]
  );
  return r;
}

module.exports = { computeForPlace, recomputePlaceScore };
