// Rincian Skor Nugas satu tempat (untuk layar detail tempat). Dipasang di /api/v1.
const express = require('express');
const pool = require('../db');
const { authenticate } = require('../middleware/auth');
const { computeForPlace } = require('../services/scoreUpdater');
const { WEIGHTS } = require('../services/nugasScore');

const router = express.Router();

// GET /places/:id/score
router.get('/places/:id/score', authenticate, async (req, res) => {
  if (!/^\d+$/.test(req.params.id)) {
    return res.status(422).json({ success: false, message: 'ID tempat tidak valid' });
  }
  try {
    const [rows] = await pool.query(
      `SELECT id, name, verification_status, nugas_score, score_updated_at
       FROM places WHERE id = ? AND is_active = 1`,
      [req.params.id]
    );
    const place = rows[0];
    const visible = place && (place.verification_status === 'verified' || req.user.role === 'admin');
    if (!visible) {
      return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    }
    const result = await computeForPlace(place.id);
    res.json({
      success: true,
      message: 'Rincian skor',
      data: {
        place_id: place.id,
        ...result,
        base_weights: WEIGHTS,
        score_updated_at: place.score_updated_at,
      },
    });
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  }
});

module.exports = router;
