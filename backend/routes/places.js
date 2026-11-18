const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');

const router = express.Router();
router.use(authenticate);

router.param('id', (req, res, next, id) => {
  if (!/^\d+$/.test(id)) {
    return res.status(422).json({ success: false, message: 'ID tempat tidak valid' });
  }
  next();
});

const TIME_RE = /^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d)?$/;

const COLS = `p.id, p.name, p.address, p.description, p.latitude, p.longitude,
  p.validation_radius_m, p.open_time, p.close_time, p.verification_status,
  p.created_by, p.owner_id, p.nugas_score, p.score_sample_count, p.score_updated_at`;

// Jarak Haversine (km) dari titik (?, ?) ke tempat. Parameter: lat, lng, lat.
const DIST =
  '(6371 * ACOS(LEAST(1, COS(RADIANS(?)) * COS(RADIANS(p.latitude)) * ' +
  'COS(RADIANS(p.longitude) - RADIANS(?)) + SIN(RADIANS(?)) * SIN(RADIANS(p.latitude)))))';

function fmt(r) {
  const out = {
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
  };
  if (r.distance_km !== undefined && r.distance_km !== null) {
    out.distance_km = Math.round(Number(r.distance_km) * 100) / 100;
  }
  return out;
}

function toNum(v) {
  if (v === undefined || v === null || v === '') return NaN;
  return Number(v);
}

function parsePlace(body, partial) {
  const b = body || {};
  const errors = {};
  const v = {};
  const present = (k) => b[k] !== undefined;

  if (!partial || present('name')) {
    const s = typeof b.name === 'string' ? b.name.trim() : '';
    if (s.length < 3 || s.length > 150) errors.name = ['Nama harus 3-150 karakter'];
    else v.name = s;
  }
  if (!partial || present('address')) {
    const s = typeof b.address === 'string' ? b.address.trim() : '';
    if (s.length < 5 || s.length > 255) errors.address = ['Alamat harus 5-255 karakter'];
    else v.address = s;
  }
  if (present('description')) {
    if (b.description === null || b.description === '') v.description = null;
    else if (typeof b.description === 'string' && b.description.length <= 2000) {
      v.description = b.description.trim();
    } else errors.description = ['Deskripsi maksimal 2000 karakter'];
  }
  if (!partial || present('latitude')) {
    const n = toNum(b.latitude);
    if (!Number.isFinite(n) || n < -90 || n > 90) {
      errors.latitude = ['Latitude harus berupa angka -90 sampai 90'];
    } else v.latitude = n;
  }
  if (!partial || present('longitude')) {
    const n = toNum(b.longitude);
    if (!Number.isFinite(n) || n < -180 || n > 180) {
      errors.longitude = ['Longitude harus berupa angka -180 sampai 180'];
    } else v.longitude = n;
  }
  if (present('validation_radius_m')) {
    const n = toNum(b.validation_radius_m);
    if (!Number.isInteger(n) || n < 20 || n > 1000) {
      errors.validation_radius_m = ['Radius harus bilangan bulat 20-1000 meter'];
    } else v.validation_radius_m = n;
  }
  for (const k of ['open_time', 'close_time']) {
    if (present(k)) {
      if (b[k] === null || b[k] === '') v[k] = null;
      else if (typeof b[k] === 'string' && TIME_RE.test(b[k])) v[k] = b[k];
      else errors[k] = ['Format jam harus HH:MM'];
    }
  }
  return { errors, v };
}

async function findPlace(id) {
  const [rows] = await pool.query(
    `SELECT ${COLS} FROM places p WHERE p.id = ? AND p.is_active = 1`,
    [id]
  );
  return rows[0] || null;
}

function canSee(place, user) {
  return (
    user.role === 'admin' ||
    place.verification_status === 'verified' ||
    place.created_by === user.id
  );
}

function serverError(res, err) {
  console.error(err.message);
  return res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
}

// GET /places?q=&min_score=&max_score=&lat=&lng=&radius_km=&sort=name|score|distance&page=&limit=&status=
router.get('/', async (req, res) => {
  const { q, sort, status } = req.query;
  const page = Math.max(1, parseInt(req.query.page, 10) || 1);
  const limit = Math.min(50, Math.max(1, parseInt(req.query.limit, 10) || 20));
  const offset = (page - 1) * limit;
  const isAdmin = req.user.role === 'admin';

  const errors = {};
  let lat = null;
  let lng = null;
  if (req.query.lat !== undefined || req.query.lng !== undefined) {
    lat = toNum(req.query.lat);
    lng = toNum(req.query.lng);
    if (!Number.isFinite(lat) || lat < -90 || lat > 90) errors.lat = ['lat harus -90 sampai 90'];
    if (!Number.isFinite(lng) || lng < -180 || lng > 180) errors.lng = ['lng harus -180 sampai 180'];
  }
  let radiusKm = null;
  if (req.query.radius_km !== undefined) {
    radiusKm = toNum(req.query.radius_km);
    if (!Number.isFinite(radiusKm) || radiusKm <= 0 || radiusKm > 100) {
      errors.radius_km = ['radius_km harus lebih dari 0 dan maksimal 100'];
    }
    if (lat === null) errors.lat = ['lat dan lng wajib diisi bila memakai radius_km'];
  }
  let minScore = null;
  let maxScore = null;
  if (req.query.min_score !== undefined) {
    minScore = toNum(req.query.min_score);
    if (!Number.isFinite(minScore)) errors.min_score = ['min_score harus angka'];
  }
  if (req.query.max_score !== undefined) {
    maxScore = toNum(req.query.max_score);
    if (!Number.isFinite(maxScore)) errors.max_score = ['max_score harus angka'];
  }
  if (Object.keys(errors).length) {
    return res.status(422).json({ success: false, message: 'Validasi gagal', errors });
  }

  const hasLoc = lat !== null && lng !== null;
  const where = ['p.is_active = 1'];
  const wp = [];
  if (!isAdmin) {
    where.push("(p.verification_status = 'verified' OR p.created_by = ?)");
    wp.push(req.user.id);
  } else if (['pending', 'verified', 'rejected'].includes(status)) {
    where.push('p.verification_status = ?');
    wp.push(status);
  }
  if (q && String(q).trim()) {
    const like = `%${String(q).trim()}%`;
    where.push('(p.name LIKE ? OR p.address LIKE ?)');
    wp.push(like, like);
  }
  if (minScore !== null) {
    where.push('p.nugas_score >= ?');
    wp.push(minScore);
  }
  if (maxScore !== null) {
    where.push('p.nugas_score <= ?');
    wp.push(maxScore);
  }
  if (hasLoc && radiusKm !== null) {
    where.push(`${DIST} <= ?`);
    wp.push(lat, lng, lat, radiusKm);
  }

  let orderBy = 'p.name ASC';
  if (sort === 'score') orderBy = 'p.nugas_score IS NULL, p.nugas_score DESC, p.name ASC';
  if (sort === 'distance' && hasLoc) orderBy = 'distance_km ASC, p.name ASC';

  try {
    const selectDist = hasLoc ? `, ${DIST} AS distance_km` : '';
    const [rows] = await pool.query(
      `SELECT ${COLS}${selectDist} FROM places p WHERE ${where.join(' AND ')}
       ORDER BY ${orderBy} LIMIT ? OFFSET ?`,
      [...(hasLoc ? [lat, lng, lat] : []), ...wp, limit, offset]
    );
    const [[{ total }]] = await pool.query(
      `SELECT COUNT(*) AS total FROM places p WHERE ${where.join(' AND ')}`,
      wp
    );
    res.json({
      success: true,
      message: 'Data tempat',
      data: { items: rows.map(fmt), page, limit, total },
    });
  } catch (err) {
    serverError(res, err);
  }
});

router.get('/:id', async (req, res) => {
  try {
    const place = await findPlace(req.params.id);
    if (!place || !canSee(place, req.user)) {
      return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    }
    res.json({ success: true, message: 'Detail tempat', data: fmt(place) });
  } catch (err) {
    serverError(res, err);
  }
});

// Mahasiswa: status awal pending. Admin: langsung verified. Pemilik tidak membuat tempat.
router.post('/', requireRole('student', 'admin'), async (req, res) => {
  const { errors, v } = parsePlace(req.body, false);
  if (Object.keys(errors).length) {
    return res.status(422).json({ success: false, message: 'Validasi gagal', errors });
  }
  const isAdmin = req.user.role === 'admin';
  try {
    const [result] = await pool.query(
      `INSERT INTO places (name, address, description, latitude, longitude,
         validation_radius_m, open_time, close_time, verification_status, created_by)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        v.name,
        v.address,
        v.description ?? null,
        v.latitude,
        v.longitude,
        isAdmin && v.validation_radius_m ? v.validation_radius_m : 100,
        v.open_time ?? null,
        v.close_time ?? null,
        isAdmin ? 'verified' : 'pending',
        req.user.id,
      ]
    );
    const place = await findPlace(result.insertId);
    res.status(201).json({
      success: true,
      message: isAdmin
        ? 'Tempat berhasil ditambahkan'
        : 'Tempat terkirim dan menunggu verifikasi admin',
      data: fmt(place),
    });
  } catch (err) {
    serverError(res, err);
  }
});

router.patch('/:id', requireRole('admin'), async (req, res) => {
  const { errors, v } = parsePlace(req.body, true);
  if (Object.keys(errors).length) {
    return res.status(422).json({ success: false, message: 'Validasi gagal', errors });
  }
  const keys = Object.keys(v);
  if (!keys.length) {
    return res.status(422).json({ success: false, message: 'Tidak ada data yang diubah' });
  }
  try {
    if (!(await findPlace(req.params.id))) {
      return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    }
    // keys berasal dari parsePlace (daftar tetap), aman dipakai sebagai nama kolom
    const sets = keys.map((k) => `${k} = ?`).join(', ');
    await pool.query(`UPDATE places SET ${sets} WHERE id = ?`, [
      ...keys.map((k) => v[k]),
      req.params.id,
    ]);
    const place = await findPlace(req.params.id);
    res.json({ success: true, message: 'Tempat diperbarui', data: fmt(place) });
  } catch (err) {
    serverError(res, err);
  }
});

router.patch('/:id/verification', requireRole('admin'), async (req, res) => {
  const status = req.body && req.body.status;
  if (!['verified', 'rejected'].includes(status)) {
    return res.status(422).json({
      success: false,
      message: 'Validasi gagal',
      errors: { status: ['Status harus verified atau rejected'] },
    });
  }
  try {
    if (!(await findPlace(req.params.id))) {
      return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    }
    await pool.query('UPDATE places SET verification_status = ? WHERE id = ?', [
      status,
      req.params.id,
    ]);
    const place = await findPlace(req.params.id);
    res.json({
      success: true,
      message: status === 'verified' ? 'Tempat diverifikasi' : 'Tempat ditolak',
      data: fmt(place),
    });
  } catch (err) {
    serverError(res, err);
  }
});

// Hapus lunak: tempat dinonaktifkan (is_active = 0), data anak tetap utuh.
router.delete('/:id', requireRole('admin'), async (req, res) => {
  try {
    if (!(await findPlace(req.params.id))) {
      return res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    }
    await pool.query('UPDATE places SET is_active = 0 WHERE id = ?', [req.params.id]);
    res.json({ success: true, message: 'Tempat dihapus' });
  } catch (err) {
    serverError(res, err);
  }
});

module.exports = router;
