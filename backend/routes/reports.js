// Laporan fasilitas (stopkontak, keramaian). Dipasang di /api/v1 (lihat index.js).
const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');
const { haversineM } = require('../utils/geo');
const { recomputePlaceScore } = require('../services/scoreUpdater');

const router = express.Router();

const MAX_ACCURACY_M = Number(process.env.MAX_ACCURACY_M) || 50;
const RATE_LIMIT_MIN = 30; // 1 laporan per tipe per tempat per user dalam rentang ini
const TYPES = ['outlets', 'crowd'];
const TYPE_LABEL = { outlets: 'stopkontak', crowd: 'keramaian' };

const num = (v) => (v === undefined || v === null || v === '' ? NaN : Number(v));
const idOk = (v) => /^\d+$/.test(String(v));

function serverError(res, err) {
  console.error(err.message);
  return res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
}

async function safeRecompute(placeId) {
  try {
    await recomputePlaceScore(placeId);
  } catch (e) {
    console.error('Gagal memperbarui skor tempat:', e.message);
  }
}

// POST /places/:id/reports  (khusus mahasiswa)
router.post('/places/:id/reports', authenticate, requireRole('student'), async (req, res) => {
  if (!idOk(req.params.id)) {
    return res.status(422).json({ success: false, message: 'ID tempat tidak valid' });
  }
  const b = req.body || {};
  const errors = {};
  const type = b.type;
  if (!TYPES.includes(type)) errors.type = ['Tipe harus outlets atau crowd'];
  const value = num(b.value);
  if (!Number.isInteger(value) || value < 1 || value > 3) errors.value = ['Nilai harus 1, 2, atau 3'];
  const lat = num(b.latitude);
  if (!Number.isFinite(lat) || lat < -90 || lat > 90) errors.latitude = ['Latitude harus -90 sampai 90'];
  const lng = num(b.longitude);
  if (!Number.isFinite(lng) || lng < -180 || lng > 180) errors.longitude = ['Longitude harus -180 sampai 180'];
  const acc = num(b.accuracy_m);
  if (!Number.isFinite(acc) || acc < 0 || acc > 99999) errors.accuracy_m = ['Akurasi lokasi (meter) wajib diisi'];
  let note = null;
  if (b.note !== undefined && b.note !== null && b.note !== '') {
    if (typeof b.note !== 'string' || b.note.length > 255) errors.note = ['Catatan maksimal 255 karakter'];
    else note = b.note.trim();
  }
  if (Object.keys(errors).length) {
    return res.status(422).json({ success: false, message: 'Validasi gagal', errors });
  }

  try {
    const [rows] = await pool.query(
      `SELECT id, latitude, longitude, validation_radius_m, verification_status
       FROM places WHERE id = ? AND is_active = 1`,
      [req.params.id]
    );
    const place = rows[0];
    if (!place) return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    if (place.verification_status !== 'verified') {
      return res.status(409).json({ success: false, message: 'Tempat belum diverifikasi admin' });
    }

    if (acc > MAX_ACCURACY_M) {
      return res.status(422).json({
        success: false,
        message: 'Akurasi GPS terlalu rendah. Pindah ke area terbuka lalu coba lagi.',
      });
    }

    const [[{ n, secs }]] = await pool.query(
      `SELECT COUNT(*) AS n,
              TIMESTAMPDIFF(SECOND, MAX(reported_at), NOW()) AS secs
       FROM reports
       WHERE user_id = ? AND place_id = ? AND type = ?
         AND validation_status = 'valid'
         AND reported_at > (NOW() - INTERVAL ${RATE_LIMIT_MIN} MINUTE)`,
      [req.user.id, place.id, type]
    );
    if (n > 0) {
      const wait = Math.max(1, Math.ceil((RATE_LIMIT_MIN * 60 - Number(secs)) / 60));
      const other = type === 'outlets' ? 'crowd' : 'outlets';
      return res.status(429).json({
        success: false,
        message:
          `Laporan ${TYPE_LABEL[type]} Anda untuk tempat ini sudah diterima. ` +
          `Anda bisa mengirim laporan ${TYPE_LABEL[type]} lagi dalam ${wait} menit. ` +
          `Laporan ${TYPE_LABEL[other]} tetap bisa dikirim sekarang.`,
      });
    }

    const distance = haversineM(lat, lng, Number(place.latitude), Number(place.longitude));
    const radius = place.validation_radius_m;
    const status = distance <= radius ? 'valid' : 'out_of_radius';

    const [result] = await pool.query(
      `INSERT INTO reports (user_id, place_id, type, value, note, latitude, longitude,
         distance_m, validation_status)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [req.user.id, place.id, type, value, note, lat, lng,
        Math.min(Math.round(distance * 10) / 10, 9999999), status]
    );

    const data = {
      id: result.insertId, place_id: place.id, type, value,
      validation_status: status, distance_m: Math.round(distance), radius_m: radius,
    };
    if (status !== 'valid') {
      return res.status(422).json({
        success: false, message: 'Lokasi Anda di luar radius tempat', data,
      });
    }
    // Beri tahu klien apakah jenis laporan lainnya masih boleh dikirim sekarang.
    const other = type === 'outlets' ? 'crowd' : 'outlets';
    const [[{ m }]] = await pool.query(
      `SELECT COUNT(*) AS m FROM reports
       WHERE user_id = ? AND place_id = ? AND type = ? AND validation_status = 'valid'
         AND reported_at > (NOW() - INTERVAL ${RATE_LIMIT_MIN} MINUTE)`,
      [req.user.id, place.id, other]
    );
    data.other_type = other;
    data.other_type_available = Number(m) === 0;
    await safeRecompute(place.id);
    return res.status(201).json({ success: true, message: 'Laporan tersimpan', data });
  } catch (err) {
    return serverError(res, err);
  }
});

// GET /places/:id/reports  (mahasiswa: hanya valid dan aktif; admin: semua)
router.get('/places/:id/reports', authenticate, async (req, res) => {
  if (!idOk(req.params.id)) {
    return res.status(422).json({ success: false, message: 'ID tempat tidak valid' });
  }
  const page = Math.max(1, parseInt(req.query.page, 10) || 1);
  const limit = Math.min(50, Math.max(1, parseInt(req.query.limit, 10) || 20));
  const isAdmin = req.user.role === 'admin';
  const where = isAdmin
    ? 'place_id = ?'
    : "place_id = ? AND validation_status = 'valid' AND moderation_status = 'active'";
  try {
    const [[{ total }]] = await pool.query(
      `SELECT COUNT(*) AS total FROM reports WHERE ${where}`, [req.params.id]
    );
    const [rows] = await pool.query(
      `SELECT id, user_id, type, value, note, distance_m, validation_status,
              moderation_status, reported_at
       FROM reports WHERE ${where} ORDER BY reported_at DESC LIMIT ? OFFSET ?`,
      [req.params.id, limit, (page - 1) * limit]
    );
    const items = rows.map((r) => {
      const o = { id: r.id, type: r.type, value: r.value, note: r.note, reported_at: r.reported_at };
      if (isAdmin) {
        o.user_id = r.user_id;
        o.distance_m = Number(r.distance_m);
        o.validation_status = r.validation_status;
        o.moderation_status = r.moderation_status;
      }
      return o;
    });
    res.json({ success: true, message: 'Data berhasil diambil', data: { items, page, limit, total } });
  } catch (err) {
    serverError(res, err);
  }
});

// PATCH /reports/:id/moderation  (admin) body: { status: 'active' | 'removed' }
router.patch('/reports/:id/moderation', authenticate, requireRole('admin'), async (req, res) => {
  if (!idOk(req.params.id)) {
    return res.status(422).json({ success: false, message: 'ID laporan tidak valid' });
  }
  const status = req.body && req.body.status;
  if (!['active', 'removed'].includes(status)) {
    return res.status(422).json({
      success: false, message: 'Validasi gagal',
      errors: { status: ['Status harus active atau removed'] },
    });
  }
  try {
    const [rows] = await pool.query('SELECT id, place_id FROM reports WHERE id = ?', [req.params.id]);
    if (!rows[0]) return res.status(404).json({ success: false, message: 'Laporan tidak ditemukan' });
    await pool.query(
      'UPDATE reports SET moderation_status = ?, moderated_by = ?, moderated_at = NOW() WHERE id = ?',
      [status, req.user.id, req.params.id]
    );
    await safeRecompute(rows[0].place_id);
    res.json({
      success: true,
      message: status === 'removed' ? 'Laporan dihapus' : 'Laporan dipulihkan',
    });
  } catch (err) {
    serverError(res, err);
  }
});

module.exports = router;
