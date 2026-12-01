const express = require('express');
const { rateLimit } = require('express-rate-limit');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const pool = require('../db');
const { authenticate } = require('../middleware/auth');

const router = express.Router();

// Pembatasan percobaan (per alamat IP) untuk mengurangi tebak password dan spam akun.
// Login: hanya percobaan GAGAL yang dihitung, jadi pemakaian normal tidak terkena.
const tooMany = (message) => ({ success: false, message });
const loginLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: Number(process.env.LOGIN_FAIL_LIMIT) || 10,
  skipSuccessfulRequests: true,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: tooMany('Terlalu banyak percobaan login. Coba lagi dalam 15 menit.'),
});
const registerLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  limit: Number(process.env.REGISTER_LIMIT) || 20,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: tooMany('Terlalu banyak pendaftaran dari jaringan ini. Coba lagi nanti.'),
});

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function signToken(user) {
  return jwt.sign({ sub: String(user.id), role: user.role }, process.env.JWT_SECRET, {
    expiresIn: process.env.JWT_EXPIRES_IN || '7d',
  });
}

function publicUser(u) {
  return { id: u.id, name: u.name, email: u.email, role: u.role };
}

router.post('/register', registerLimiter, async (req, res) => {
  const { name, email, password, role } = req.body || {};
  const errors = {};
  if (!name || name.trim().length < 2) errors.name = ['Nama minimal 2 karakter'];
  if (!email || !EMAIL_RE.test(email)) errors.email = ['Email tidak valid'];
  if (!password || password.length < 8) errors.password = ['Password minimal 8 karakter'];
  if (role && !['student', 'owner'].includes(role)) errors.role = ['Role harus student atau owner'];
  if (Object.keys(errors).length) {
    return res.status(422).json({ success: false, message: 'Validasi gagal', errors });
  }

  try {
    const hash = await bcrypt.hash(password, 10);
    const cleanEmail = email.trim().toLowerCase();
    const finalRole = role || 'student';
    const [result] = await pool.query(
      'INSERT INTO users (name, email, password_hash, role) VALUES (?, ?, ?, ?)',
      [name.trim(), cleanEmail, hash, finalRole]
    );
    const user = { id: result.insertId, name: name.trim(), email: cleanEmail, role: finalRole };
    res.status(201).json({
      success: true,
      message: 'Registrasi berhasil',
      data: { token: signToken(user), user },
    });
  } catch (err) {
    if (err.code === 'ER_DUP_ENTRY') {
      return res.status(409).json({ success: false, message: 'Email sudah terdaftar' });
    }
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  }
});

router.post('/login', loginLimiter, async (req, res) => {
  const { email, password } = req.body || {};
  if (!email || !password) {
    return res.status(422).json({ success: false, message: 'Email dan password wajib diisi' });
  }
  try {
    const [rows] = await pool.query(
      'SELECT id, name, email, password_hash, role, is_active FROM users WHERE email = ?',
      [email.trim().toLowerCase()]
    );
    const user = rows[0];
    const ok = user && user.is_active && (await bcrypt.compare(password, user.password_hash));
    if (!ok) {
      return res.status(401).json({ success: false, message: 'Email atau password salah' });
    }
    res.json({
      success: true,
      message: 'Login berhasil',
      data: { token: signToken(user), user: publicUser(user) },
    });
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  }
});

router.get('/me', authenticate, async (req, res) => {
  try {
    const [rows] = await pool.query(
      'SELECT id, name, email, role FROM users WHERE id = ? AND is_active = 1',
      [req.user.id]
    );
    if (!rows[0]) {
      return res.status(404).json({ success: false, message: 'Pengguna tidak ditemukan' });
    }
    res.json({ success: true, message: 'Data profil', data: rows[0] });
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Terjadi kesalahan server' });
  }
});

module.exports = router;
