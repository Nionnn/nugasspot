// Favorit mahasiswa. Dipasang di /api/v1 (lihat index.js).
//   GET    /favorites            daftar favorit milik sendiri
//   PUT    /places/:id/favorite  tambah (idempoten)
//   DELETE /places/:id/favorite  hapus  (idempoten)
// Tempat yang dinonaktifkan atau belum terverifikasi tidak ditampilkan di daftar,
// tetapi barisnya tetap ada; jadi kembali muncul bila tempat aktif/terverifikasi lagi.
const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');

const router = express.Router();
router.use(['/favorites', '/places/:id/favorite'], authenticate, requireRole('student'));

function serverError(res, err) {
  console.error(err.message);
  return res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
}

const idOk = (v) => /^\d+$/.test(String(v));

router.get('/favorites', async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT p.id, p.name, p.address, p.description, p.latitude, p.longitude,
              p.validation_radius_m, p.open_time, p.close_time, p.verification_status,
              p.created_by, p.owner_id, p.nugas_score, p.score_sample_count,
              p.score_updated_at, f.created_at AS favorited_at
       FROM favorites f
       JOIN places p ON p.id = f.place_id
       WHERE f.user_id = ? AND p.is_active = 1 AND p.verification_status = 'verified'
       ORDER BY f.created_at DESC`,
      [req.user.id]
    );
    const items = rows.map((r) => ({
      id: r.id,
      name: r.name,
      address: r.address,
      description: r.description,
      latitude: Number(r.latitude),
      longitude: Number(r.longitude),
      validation_radius_m: r.validation_radius_m,
      open_time: r.open_time ? String(r.open_time).slice(0, 5) : null,
      close_time: r.close_time ? String(r.close_time).slice(0, 5) : null,
      verification_status: r.verification_status,
      created_by: r.created_by,
      owner_id: r.owner_id,
      nugas_score: r.nugas_score === null ? null : Number(r.nugas_score),
      score_sample_count: r.score_sample_count,
      score_updated_at: r.score_updated_at,
      favorited_at: r.favorited_at,
    }));
    res.json({ success: true, message: 'Daftar favorit', data: { items, total: items.length } });
  } catch (err) {
    serverError(res, err);
  }
});

router.put('/places/:id/favorite', async (req, res) => {
  if (!idOk(req.params.id)) {
    return res.status(422).json({ success: false, message: 'ID tempat tidak valid' });
  }
  try {
    const [rows] = await pool.query(
      `SELECT id FROM places
       WHERE id = ? AND is_active = 1 AND verification_status = 'verified'`,
      [req.params.id]
    );
    if (!rows[0]) {
      return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    }
    await pool.query('INSERT IGNORE INTO favorites (user_id, place_id) VALUES (?, ?)', [
      req.user.id,
      rows[0].id,
    ]);
    res.json({
      success: true,
      message: 'Ditambahkan ke favorit',
      data: { place_id: rows[0].id, is_favorite: true },
    });
  } catch (err) {
    serverError(res, err);
  }
});

router.delete('/places/:id/favorite', async (req, res) => {
  if (!idOk(req.params.id)) {
    return res.status(422).json({ success: false, message: 'ID tempat tidak valid' });
  }
  try {
    await pool.query('DELETE FROM favorites WHERE user_id = ? AND place_id = ?', [
      req.user.id,
      req.params.id,
    ]);
    res.json({
      success: true,
      message: 'Dihapus dari favorit',
      data: { place_id: Number(req.params.id), is_favorite: false },
    });
  } catch (err) {
    serverError(res, err);
  }
});

module.exports = router;
