require('dotenv').config();
const express = require('express');
const cors = require('cors');
const pool = require('./db');
const authRoutes = require('./routes/auth');
const { authenticate, requireRole } = require('./middleware/auth');

const app = express();
// Di Railway, permintaan lewat 1 proxy. Tanpa ini, semua pengguna terlihat berasal dari
// IP proxy yang sama, sehingga batas percobaan login/daftar berlaku untuk SEMUA orang.
app.set('trust proxy', 1);
app.use(cors());
app.use(express.json());

app.get('/api/v1/health', (req, res) =>
  res.json({ success: true, message: 'NugasSpot API berjalan' })
);

app.get('/api/v1/health/db', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ success: true, message: 'Koneksi database berhasil' });
  } catch (err) {
    console.error(err.message);
    res.status(500).json({ success: false, message: 'Koneksi database gagal' });
  }
});

app.use('/api/v1/auth', authRoutes);
app.use('/api/v1/places', require('./routes/places'));
app.use('/api/v1', require('./routes/measurements'));
app.use('/api/v1', require('./routes/scores'));
app.use('/api/v1', require('./routes/reports'));
app.use('/api/v1', require('./routes/admin'));
app.use('/api/v1', require('./routes/favorites'));
app.use('/api/v1', require('./routes/claims'));
app.use('/api/v1', require('./routes/owner_places'));
app.get('/api/v1/admin/ping', authenticate, requireRole('admin'), (req, res) =>
  res.json({ success: true, message: 'Halo admin' })
);

app.listen(process.env.PORT || 3000, () => console.log('API jalan'));
