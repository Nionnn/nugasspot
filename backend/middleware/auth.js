const jwt = require('jsonwebtoken');
const pool = require('../db');

// Memeriksa token, lalu memuat peran TERBARU dari database. Dengan begitu akun yang
// dinonaktifkan langsung kehilangan akses, dan perubahan peran berlaku tanpa menunggu
// token kedaluwarsa.
async function authenticate(req, res, next) {
  const header = req.headers.authorization || '';
  const [scheme, token] = header.split(' ');
  if (scheme !== 'Bearer' || !token) {
    return res.status(401).json({ success: false, message: 'Token tidak ditemukan' });
  }

  let payload;
  try {
    payload = jwt.verify(token, process.env.JWT_SECRET);
  } catch (err) {
    return res.status(401).json({ success: false, message: 'Token tidak valid atau kedaluwarsa' });
  }

  try {
    const id = Number(payload.sub);
    const [rows] = await pool.query('SELECT role, is_active FROM users WHERE id = ?', [id]);
    const user = rows[0];
    if (!user || !user.is_active) {
      return res
        .status(401)
        .json({ success: false, message: 'Akun tidak ditemukan atau tidak aktif' });
    }
    req.user = { id, role: user.role };
    next();
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  }
}

function requireRole(...roles) {
  return (req, res, next) => {
    if (!req.user || !roles.includes(req.user.role)) {
      return res.status(403).json({ success: false, message: 'Akses ditolak' });
    }
    next();
  };
}

module.exports = { authenticate, requireRole };
