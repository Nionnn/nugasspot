// Pengukuran (kebisingan + internet), validasi GPS Haversine, dan endpoint speed test.
// Dipasang di /api/v1 (lihat index.js). Autentikasi dipasang per-route agar tidak
// mencegat endpoint lain seperti /auth/login.
const crypto = require('crypto');
const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');
const { haversineM } = require('../utils/geo');
const { noiseScore, internetScore } = require('../services/measurementScore');
const { recomputePlaceScore } = require('../services/scoreUpdater');

const router = express.Router();

const MAX_ACCURACY_M = Number(process.env.MAX_ACCURACY_M) || 50;
const MAX_AGE_MIN = 15; // measured_at tidak boleh lebih tua dari ini
const MAX_FUTURE_MIN = 2;
const PAYLOAD_DEFAULT = 2 * 1024 * 1024;
const PAYLOAD_MIN = 100 * 1024;
const PAYLOAD_MAX = 5 * 1024 * 1024;

const idParam = (req, res, next) => {
  if (!/^\d+$/.test(req.params.id)) {
    return res.status(422).json({ success: false, message: 'ID tempat tidak valid' });
  }
  next();
};

function serverError(res, err) {
  console.error(err.message);
  return res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
}

const num = (v) => (v === undefined || v === null || v === '' ? NaN : Number(v));

function inRange(errors, key, v, lo, hi, msg) {
  if (!Number.isFinite(v) || v < lo || v > hi) {
    errors[key] = [msg];
    return false;
  }
  return true;
}

function parseMeasurement(body) {
  const b = body || {};
  const errors = {};
  const v = {};
  v.noise_db = num(b.noise_db);
  inRange(errors, 'noise_db', v.noise_db, 20, 120, 'Estimasi kebisingan harus 20-120 dB');
  v.download_mbps = num(b.download_mbps);
  inRange(errors, 'download_mbps', v.download_mbps, 0, 2000, 'Download harus 0-2000 Mbps');
  v.ping_ms = num(b.ping_ms);
  inRange(errors, 'ping_ms', v.ping_ms, 0, 10000, 'Ping harus 0-10000 ms');
  v.latitude = num(b.latitude);
  inRange(errors, 'latitude', v.latitude, -90, 90, 'Latitude harus -90 sampai 90');
  v.longitude = num(b.longitude);
  inRange(errors, 'longitude', v.longitude, -180, 180, 'Longitude harus -180 sampai 180');
  v.accuracy_m = num(b.accuracy_m);
  inRange(errors, 'accuracy_m', v.accuracy_m, 0, 99999, 'Akurasi lokasi (meter) wajib diisi');
  v.is_simulated = b.is_simulated === true ? 1 : 0;

  let measuredAt = new Date();
  if (b.measured_at !== undefined && b.measured_at !== null && b.measured_at !== '') {
    const t = new Date(b.measured_at);
    const now = Date.now();
    if (
      Number.isNaN(t.getTime()) ||
      t.getTime() < now - MAX_AGE_MIN * 60000 ||
      t.getTime() > now + MAX_FUTURE_MIN * 60000
    ) {
      errors.measured_at = [`Waktu pengukuran harus dalam ${MAX_AGE_MIN} menit terakhir`];
    } else measuredAt = t;
  }
  v.measured_at = measuredAt;
  return { errors, v };
}

// POST /places/:id/measurements  (khusus mahasiswa)
router.post(
  '/places/:id/measurements',
  authenticate,
  requireRole('student'),
  idParam,
  async (req, res) => {
    const { errors, v } = parseMeasurement(req.body);
    if (Object.keys(errors).length) {
      return res.status(422).json({ success: false, message: 'Validasi gagal', errors });
    }
    try {
      const [rows] = await pool.query(
        `SELECT id, name, latitude, longitude, validation_radius_m, verification_status
         FROM places WHERE id = ? AND is_active = 1`,
        [req.params.id]
      );
      const place = rows[0];
      if (!place) {
        return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
      }
      if (place.verification_status !== 'verified') {
        return res
          .status(409)
          .json({ success: false, message: 'Tempat belum diverifikasi admin' });
      }

      const distance = haversineM(
        v.latitude, v.longitude, Number(place.latitude), Number(place.longitude)
      );
      const radius = place.validation_radius_m;

      let status = 'valid';
      let reason = null;
      if (v.accuracy_m > MAX_ACCURACY_M) {
        status = 'rejected_accuracy';
        reason = `Akurasi GPS ${Math.round(v.accuracy_m)} m melebihi batas ${MAX_ACCURACY_M} m`;
      } else if (distance > radius) {
        status = 'rejected_distance';
        reason = `Jarak ${Math.round(distance)} m melebihi radius ${radius} m`;
      }

      const ok = status === 'valid';
      const nScore = ok ? noiseScore(v.noise_db) : null;
      const iScore = ok ? internetScore(v.download_mbps, v.ping_ms) : null;

      const [result] = await pool.query(
        `INSERT INTO measurements (user_id, place_id, noise_db, noise_score, download_mbps,
           ping_ms, internet_score, latitude, longitude, gps_accuracy_m, distance_m, measured_at,
           validation_status, validation_reason, is_simulated)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          req.user.id, place.id, v.noise_db, nScore, v.download_mbps, v.ping_ms, iScore,
          v.latitude, v.longitude, v.accuracy_m, Math.min(Math.round(distance * 10) / 10, 9999999),
          v.measured_at, status, reason, v.is_simulated,
        ]
      );

      const data = {
        id: result.insertId,
        place_id: place.id,
        validation_status: status,
        distance_m: Math.round(distance),
        radius_m: radius,
        accuracy_m: v.accuracy_m,
      };
      if (!ok) {
        return res.status(422).json({
          success: false,
          message: status === 'rejected_accuracy'
            ? 'Akurasi GPS terlalu rendah. Pindah ke area terbuka lalu coba lagi.'
            : 'Lokasi pengukuran di luar radius tempat',
          data,
        });
      }
      // Skor tempat diperbarui setelah ada pengukuran valid baru. Kegagalan di sini tidak
      // boleh menggagalkan penyimpanan pengukuran yang sudah berhasil.
      try {
        await recomputePlaceScore(place.id);
      } catch (e) {
        console.error('Gagal memperbarui skor tempat:', e.message);
      }
      return res.status(201).json({
        success: true,
        message: 'Pengukuran tersimpan',
        data: {
          ...data,
          noise_db: v.noise_db,
          noise_score: nScore,
          download_mbps: v.download_mbps,
          ping_ms: v.ping_ms,
          internet_score: iScore,
          is_simulated: !!v.is_simulated,
        },
      });
    } catch (err) {
      return serverError(res, err);
    }
  }
);

// GET /places/:id/measurements  (mahasiswa: hanya valid; admin: semua)
router.get('/places/:id/measurements', authenticate, idParam, async (req, res) => {
  const page = Math.max(1, parseInt(req.query.page, 10) || 1);
  const limit = Math.min(50, Math.max(1, parseInt(req.query.limit, 10) || 20));
  const isAdmin = req.user.role === 'admin';
  const where = isAdmin ? 'place_id = ?' : "place_id = ? AND validation_status = 'valid'";
  try {
    const [[{ total }]] = await pool.query(
      `SELECT COUNT(*) AS total FROM measurements WHERE ${where}`, [req.params.id]
    );
    const [rows] = await pool.query(
      `SELECT id, user_id, noise_db, noise_score, download_mbps, ping_ms, internet_score,
              distance_m, gps_accuracy_m AS accuracy_m, measured_at, validation_status, validation_reason,
              is_simulated
       FROM measurements WHERE ${where}
       ORDER BY measured_at DESC LIMIT ? OFFSET ?`,
      [req.params.id, limit, (page - 1) * limit]
    );
    const items = rows.map((r) => {
      const out = {
        id: r.id,
        noise_db: Number(r.noise_db),
        noise_score: r.noise_score === null ? null : Number(r.noise_score),
        download_mbps: Number(r.download_mbps),
        ping_ms: Number(r.ping_ms),
        internet_score: r.internet_score === null ? null : Number(r.internet_score),
        measured_at: r.measured_at,
        is_simulated: !!r.is_simulated,
      };
      if (isAdmin) {
        out.user_id = r.user_id;
        out.distance_m = Number(r.distance_m);
        out.accuracy_m = Number(r.accuracy_m);
        out.validation_status = r.validation_status;
        out.validation_reason = r.validation_reason;
      }
      return out;
    });
    res.json({ success: true, message: 'Data berhasil diambil', data: { items, page, limit, total } });
  } catch (err) {
    serverError(res, err);
  }
});

// GET /speedtest/ping : respons sangat kecil untuk mengukur latensi.
router.get('/speedtest/ping', authenticate, (req, res) => {
  res.set('Cache-Control', 'no-store');
  res.json({ success: true, message: 'pong', data: { server_time: Date.now() } });
});

// GET /speedtest/payload?bytes=2097152 : data acak untuk mengukur download.
router.get('/speedtest/payload', authenticate, (req, res) => {
  const raw = req.query.bytes === undefined ? PAYLOAD_DEFAULT : Number(req.query.bytes);
  if (!Number.isInteger(raw) || raw < PAYLOAD_MIN || raw > PAYLOAD_MAX) {
    return res.status(422).json({
      success: false,
      message: 'Validasi gagal',
      errors: { bytes: [`Ukuran harus ${PAYLOAD_MIN}-${PAYLOAD_MAX} byte`] },
    });
  }
  res.set({
    'Content-Type': 'application/octet-stream',
    'Content-Length': String(raw),
    'Cache-Control': 'no-store',
  });
  res.send(crypto.randomBytes(raw));
});

module.exports = router;
