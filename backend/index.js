require('dotenv').config();
const express = require('express');
const cors = require('cors');
const pool = require('./db');

const app = express();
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

app.listen(process.env.PORT || 3000, () => console.log('API jalan'));
