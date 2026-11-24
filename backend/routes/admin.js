// Endpoint khusus admin. Dipasang di /api/v1 (lihat index.js).
//   GET   /admin/reports?status=active|removed|all&page=&limit=
//   GET   /admin/claims?status=pending|approved|rejected|all&page=&limit=
//   PATCH /admin/claims/:id   body {decision: approve|reject, note?}
// Moderasi satu laporan memakai PATCH /reports/:id/moderation (routes/reports.js).
const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');

const router = express.Router();
router.use('/admin', authenticate, requireRole('admin'));

function paging(req) {
  const page = Math.max(1, parseInt(req.query.page, 10) || 1);
  const limit = Math.min(50, Math.max(1, parseInt(req.query.limit, 10) || 20));
  return { page, limit };
}

function invalid(res, field, msg) {
  return res.status(422).json({
    success: false,
    message: 'Validasi gagal',
    errors: { [field]: [msg] },
  });
}

router.get('/admin/reports', async (req, res) => {
  const status = req.query.status === undefined ? 'active' : String(req.query.status);
  if (!['active', 'removed', 'all'].includes(status)) {
    return invalid(res, 'status', 'Status harus active, removed, atau all');
  }
  const { page, limit } = paging(req);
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

router.get('/admin/claims', async (req, res) => {
  const status = req.query.status === undefined ? 'pending' : String(req.query.status);
  if (!['pending', 'approved', 'rejected', 'all'].includes(status)) {
    return invalid(res, 'status', 'Status harus pending, approved, rejected, atau all');
  }
  const { page, limit } = paging(req);
  const where = status === 'all' ? '1 = 1' : 'c.status = ?';
  const wp = status === 'all' ? [] : [status];
  try {
    const [[{ total }]] = await pool.query(
      `SELECT COUNT(*) AS total FROM place_claims c WHERE ${where}`, wp
    );
    const [items] = await pool.query(
      `SELECT c.id, c.place_id, p.name AS place_name, p.address AS place_address,
              c.owner_user_id, u.name AS owner_name, u.email AS owner_email,
              c.evidence, c.status, c.admin_note, c.reviewed_at, c.created_at
       FROM place_claims c
       JOIN places p ON p.id = c.place_id
       JOIN users u ON u.id = c.owner_user_id
       WHERE ${where}
       ORDER BY c.created_at DESC, c.id DESC LIMIT ? OFFSET ?`,
      [...wp, limit, (page - 1) * limit]
    );
    res.json({ success: true, message: 'Data klaim', data: { items, page, limit, total } });
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  }
});

router.patch('/admin/claims/:id', async (req, res) => {
  if (!/^\d+$/.test(req.params.id)) {
    return res.status(404).json({ success: false, message: 'Klaim tidak ditemukan' });
  }
  const decision = req.body.decision;
  if (!['approve', 'reject'].includes(decision)) {
    return invalid(res, 'decision', 'Keputusan harus approve atau reject');
  }
  const note = typeof req.body.note === 'string' ? req.body.note.trim().slice(0, 255) : '';
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();
    const [claims] = await conn.query(
      'SELECT id, place_id, owner_user_id, status FROM place_claims WHERE id = ? FOR UPDATE',
      [req.params.id]
    );
    const claim = claims[0];
    if (!claim) {
      await conn.rollback();
      return res.status(404).json({ success: false, message: 'Klaim tidak ditemukan' });
    }
    if (claim.status !== 'pending') {
      await conn.rollback();
      return res.status(409).json({ success: false, message: 'Klaim sudah diproses' });
    }
    if (decision === 'approve') {
      const [places] = await conn.query(
        'SELECT id, owner_id FROM places WHERE id = ? FOR UPDATE', [claim.place_id]
      );
      if (!places[0] || places[0].owner_id !== null) {
        await conn.rollback();
        return res.status(409).json({ success: false, message: 'Tempat sudah dimiliki pemilik lain' });
      }
      await conn.query('UPDATE places SET owner_id = ? WHERE id = ?',
        [claim.owner_user_id, claim.place_id]);
      await conn.query(
        `UPDATE place_claims SET status = 'rejected', admin_note = ?, reviewed_by = ?, reviewed_at = NOW()
         WHERE place_id = ? AND status = 'pending' AND id <> ?`,
        ['Tempat sudah diklaim pemilik lain', req.user.id, claim.place_id, claim.id]
      );
    }
    await conn.query(
      `UPDATE place_claims SET status = ?, admin_note = ?, reviewed_by = ?, reviewed_at = NOW()
       WHERE id = ?`,
      [decision === 'approve' ? 'approved' : 'rejected', note || null, req.user.id, claim.id]
    );
    await conn.commit();
    res.json({
      success: true,
      message: decision === 'approve' ? 'Klaim disetujui' : 'Klaim ditolak',
      data: { id: Number(claim.id), status: decision === 'approve' ? 'approved' : 'rejected' },
    });
  } catch (err) {
    await conn.rollback();
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  } finally {
    conn.release();
  }
});

module.exports = router;
