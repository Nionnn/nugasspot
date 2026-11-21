// Normalisasi nilai mentah pengukuran ke skala 0-10 (semakin tinggi semakin nyaman).
// Nilai mentah tetap disimpan terpisah agar aturan bisa dikalibrasi ulang tanpa kehilangan data.
// Aturan ini adalah rancangan awal; dokumentasi: docs/measurement.md

const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));
const round2 = (v) => Math.round(v * 100) / 100;

// Estimasi dB dari mikrofon (tidak terkalibrasi). <=35 dB -> 10, >=85 dB -> 0, linear.
const NOISE_QUIET_DB = 35;
const NOISE_LOUD_DB = 85;
function noiseScore(db) {
  return round2(clamp((10 * (NOISE_LOUD_DB - db)) / (NOISE_LOUD_DB - NOISE_QUIET_DB), 0, 10));
}

// Download: 0 Mbps -> 0, >=25 Mbps -> 10, linear. Ping: <=30 ms -> 10, >=300 ms -> 0, linear.
// Internet = 70% download + 30% ping. Upload tidak dihitung pada versi awal.
const DL_FULL_MBPS = 25;
const PING_BEST_MS = 30;
const PING_WORST_MS = 300;
function internetScore(downloadMbps, pingMs) {
  const dl = clamp((10 * downloadMbps) / DL_FULL_MBPS, 0, 10);
  const pg = clamp((10 * (PING_WORST_MS - pingMs)) / (PING_WORST_MS - PING_BEST_MS), 0, 10);
  return round2(0.7 * dl + 0.3 * pg);
}

module.exports = { noiseScore, internetScore };
