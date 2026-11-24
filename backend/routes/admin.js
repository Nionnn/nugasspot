// Endpoint khusus admin. Dipasang di /api/v1 (lihat index.js).
//   GET /admin/reports?status=active|removed|all&page=&limit=
// Moderasi satu laporan memakai PATCH /reports/:id/moderation (routes/reports.js).
const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');

const router = express.Router();
router.use('/admin', authenticate, requireRole('admin'));

router.get('/admin/reports', async (req, res) => {
  const status = req.query.status === undefined ? 'active' : String(req.query.status);
  if (!['active', 'removed', 'all'].includes(status)) {
    return res.status(422).json({
      success: false,
      message: 'Validasi gagal',
      errors: { status: ['Status harus active, removed, atau all'] },
    });
  }
  const page = Math.max(1, parseInt(req.query.page, 10) || 1);
  const limit = Math.min(50, Math.max(1, parseInt(req.query.limit, 10) || 20));
  const where = status === 'all' ? '1 = 1' : 'r.moderation_status = ?';
  const wp = status === 'all' ? [] : [status];
  try {
    const [[{ total }]] = await pool.query(
      `SELECT COUNT(*) AS total FROM reports r WHERE ${where}`, wp
    );
    const [rows] = await pool.query(
      `SELECT r.id, r.place_id, p.name AS place_name, r.user_id, u.name AS user_name,
              r.type, r.value, r.note, r.distance_m, r.validation_status,
              r.moderation_status, r.reported_at
       FROM reports r
       JOIN places p ON p.id = r.place_id
       JOIN users u ON u.id = r.user_id
       WHERE ${where}
       ORDER BY r.reported_at DESC LIMIT ? OFFSET ?`,
      [...wp, limit, (page - 1) * limit]
    );
    const items = rows.map((r) => ({ ...r, distance_m: Number(r.distance_m) }));
    res.json({ success: true, message: 'Data laporan', data: { items, page, limit, total } });
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  }
});

module.exports = router;
