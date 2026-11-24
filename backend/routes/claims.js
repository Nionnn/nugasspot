// Klaim tempat & dashboard pemilik. Dipasang di /api/v1 (lihat index.js).
//   POST /places/:id/claims   ajukan klaim (owner)
//   GET  /claims/mine         daftar klaim milik sendiri (owner)
//   GET  /owner/dashboard     ringkasan tempat milik owner (owner)
// Middleware dipasang per-route (bukan router.use tanpa path) agar tidak
// memengaruhi router lain.
const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');

const router = express.Router();
const ownerOnly = [authenticate, requireRole('owner')];
const idOk = (v) => /^\d+$/.test(String(v));

function serverError(res, err) {
  console.error(err.message);
  return res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
}

router.post('/places/:id/claims', ownerOnly, async (req, res) => {
  if (!idOk(req.params.id)) {
    return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
  }
  const evidence = typeof req.body.evidence === 'string' ? req.body.evidence.trim() : '';
  if (evidence.length < 10 || evidence.length > 1000) {
    return res.status(422).json({
      success: false,
      message: 'Validasi gagal',
      errors: { evidence: ['Bukti kepemilikan wajib diisi (10-1000 karakter)'] },
    });
  }
  try {
    const [places] = await pool.query(
      'SELECT id, verification_status, is_active, owner_id FROM places WHERE id = ?',
      [req.params.id]
    );
    const place = places[0];
    if (!place || !place.is_active || place.verification_status !== 'verified') {
      return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    }
    if (place.owner_id !== null) {
      const mine = Number(place.owner_id) === req.user.id;
      return res.status(409).json({
        success: false,
        message: mine ? 'Tempat ini sudah menjadi milik Anda' : 'Tempat ini sudah dimiliki pemilik lain',
      });
    }
    const [pending] = await pool.query(
      "SELECT id FROM place_claims WHERE place_id = ? AND owner_user_id = ? AND status = 'pending'",
      [place.id, req.user.id]
    );
    if (pending.length > 0) {
      return res.status(409).json({
        success: false,
        message: 'Klaim Anda untuk tempat ini masih menunggu persetujuan',
      });
    }
    const [result] = await pool.query(
      'INSERT INTO place_claims (place_id, owner_user_id, evidence) VALUES (?, ?, ?)',
      [place.id, req.user.id, evidence]
    );
    res.status(201).json({
      success: true,
      message: 'Klaim diajukan, menunggu persetujuan admin',
      data: { id: result.insertId, place_id: Number(place.id), status: 'pending' },
    });
  } catch (err) {
    serverError(res, err);
  }
});

router.get('/claims/mine', ownerOnly, async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT c.id, c.place_id, p.name AS place_name, p.address AS place_address,
              c.evidence, c.status, c.admin_note, c.reviewed_at, c.created_at
       FROM place_claims c JOIN places p ON p.id = c.place_id
       WHERE c.owner_user_id = ?
       ORDER BY c.created_at DESC, c.id DESC`,
      [req.user.id]
    );
    res.json({ success: true, message: 'Klaim saya', data: rows });
  } catch (err) {
    serverError(res, err);
  }
});

router.get('/owner/dashboard', ownerOnly, async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT p.id, p.name, p.address, p.nugas_score, p.score_sample_count, p.score_updated_at,
         (SELECT COUNT(*) FROM measurements m
            WHERE m.place_id = p.id AND m.validation_status = 'valid'
              AND m.moderation_status = 'active') AS measurement_count,
         (SELECT COUNT(*) FROM reports r
            WHERE r.place_id = p.id AND r.validation_status = 'valid'
              AND r.moderation_status = 'active') AS report_count,
         (SELECT COUNT(*) FROM favorites f WHERE f.place_id = p.id) AS favorite_count
       FROM places p WHERE p.owner_id = ? ORDER BY p.name`,
      [req.user.id]
    );
    const places = rows.map((r) => ({
      id: Number(r.id),
      name: r.name,
      address: r.address,
      nugas_score: r.nugas_score === null ? null : Number(r.nugas_score),
      score_sample_count: Number(r.score_sample_count),
      score_updated_at: r.score_updated_at,
      measurement_count: Number(r.measurement_count),
      report_count: Number(r.report_count),
      favorite_count: Number(r.favorite_count),
    }));
    const sum = (k) => places.reduce((a, p) => a + p[k], 0);
    res.json({
      success: true,
      message: 'Dashboard pemilik',
      data: {
        places,
        totals: {
          places: places.length,
          measurements: sum('measurement_count'),
          reports: sum('report_count'),
          favorites: sum('favorite_count'),
        },
      },
    });
  } catch (err) {
    serverError(res, err);
  }
});

module.exports = router;
