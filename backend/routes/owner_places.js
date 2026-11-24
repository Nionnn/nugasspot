// Owner mengelola info tempat miliknya. Dipasang di /api/v1 (lihat index.js).
//   GET   /owner/places/:id   info yang bisa diedit (owner pemilik tempat)
//   PATCH /owner/places/:id   body {description?, open_time?, close_time?}
// Nama, alamat, dan koordinat sengaja tidak bisa diubah owner (memengaruhi validasi GPS).
const express = require('express');
const pool = require('../db');
const { authenticate, requireRole } = require('../middleware/auth');

const router = express.Router();
const ownerOnly = [authenticate, requireRole('owner')];
const TIME_RE = /^([01]\d|2[0-3]):[0-5]\d$/;

function serverError(res, err) {
  console.error(err.message);
  return res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
}

async function loadOwned(req, res) {
  if (!/^\d+$/.test(req.params.id)) {
    res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    return null;
  }
  const [rows] = await pool.query(
    'SELECT id, name, address, description, open_time, close_time, owner_id FROM places WHERE id = ?',
    [req.params.id]
  );
  const p = rows[0];
  if (!p) {
    res.status(404).json({ success: false, message: 'Tempat tidak ditemukan' });
    return null;
  }
  if (p.owner_id === null || Number(p.owner_id) !== req.user.id) {
    res.status(403).json({ success: false, message: 'Anda bukan pemilik tempat ini' });
    return null;
  }
  return p;
}

const view = (p) => ({
  id: Number(p.id),
  name: p.name,
  address: p.address,
  description: p.description,
  open_time: p.open_time ? String(p.open_time).slice(0, 5) : null,
  close_time: p.close_time ? String(p.close_time).slice(0, 5) : null,
});

router.get('/owner/places/:id', ownerOnly, async (req, res) => {
  try {
    const p = await loadOwned(req, res);
    if (p) res.json({ success: true, message: 'Info tempat', data: view(p) });
  } catch (err) {
    serverError(res, err);
  }
});

router.patch('/owner/places/:id', ownerOnly, async (req, res) => {
  try {
    const p = await loadOwned(req, res);
    if (!p) return;
    const body = req.body || {};
    const sets = [];
    const vals = [];
    const errors = {};

    if ('description' in body) {
      if (body.description === null || body.description === '') {
        sets.push('description = ?'); vals.push(null);
      } else if (typeof body.description === 'string' && body.description.trim().length <= 1000) {
        sets.push('description = ?'); vals.push(body.description.trim());
      } else {
        errors.description = ['Deskripsi maksimal 1000 karakter'];
      }
    }
    for (const f of ['open_time', 'close_time']) {
      if (!(f in body)) continue;
      if (body[f] === null || body[f] === '') {
        sets.push(`${f} = ?`); vals.push(null);
      } else if (typeof body[f] === 'string' && TIME_RE.test(body[f])) {
        sets.push(`${f} = ?`); vals.push(body[f]);
      } else {
        errors[f] = ['Format jam harus HH:MM (00:00-23:59)'];
      }
    }
    if (sets.length === 0 && Object.keys(errors).length === 0) {
      errors.body = ['Isi minimal satu field: description, open_time, atau close_time'];
    }
    if (Object.keys(errors).length > 0) {
      return res.status(422).json({ success: false, message: 'Validasi gagal', errors });
    }
    await pool.query(`UPDATE places SET ${sets.join(', ')} WHERE id = ?`, [...vals, p.id]);
    const [rows] = await pool.query(
      'SELECT id, name, address, description, open_time, close_time, owner_id FROM places WHERE id = ?',
      [p.id]
    );
    res.json({ success: true, message: 'Info tempat diperbarui', data: view(rows[0]) });
  } catch (err) {
    serverError(res, err);
  }
});

module.exports = router;
