// Jalankan: node --test backend/test/nugasScore.test.js
// Setiap angka harapan dihitung manual (lihat komentar) sebagai pembanding, sesuai strategi
// pengujian di briefing: "perhitungan skor dengan data contoh yang telah dihitung manual".
const test = require('node:test');
const assert = require('node:assert/strict');
const { computeNugasScore } = require('../services/nugasScore');

const NOW = Date.UTC(2026, 10, 23, 12, 0, 0);
const daysAgo = (d) => new Date(NOW - d * 24 * 60 * 60 * 1000);
const m = (noise, internet, d = 0, sim = false) => ({
  noise_score: noise,
  internet_score: internet,
  measured_at: daysAgo(d),
  is_simulated: sim,
});
const r = (type, value, d = 0) => ({ type, value, reported_at: daysAgo(d) });

test('semua komponen tersedia', () => {
  // Tenang rata-rata (8+6+7)/3 = 7; Internet = 10
  // Stopkontak: nilai 3,3,2 -> skor 10,10,5 -> rata-rata 8,333; Keramaian: 2,2,2 -> 6
  // Skor = 0,35*7 + 0,30*10 + 0,20*8,333 + 0,15*6 = 2,45 + 3 + 1,667 + 0,9 = 8,017 -> 8,0
  const res = computeNugasScore({
    now: NOW,
    measurements: [m(8, 10), m(6, 10), m(7, 10)],
    reports: [r('outlets', 3), r('outlets', 3), r('outlets', 2), r('crowd', 2), r('crowd', 2), r('crowd', 2)],
  });
  assert.equal(res.status, 'ok');
  assert.equal(res.score, 8.0);
  assert.equal(res.sample_count, 3);
  assert.deepEqual(res.components, { quiet: 7, internet: 10, outlets: 8.3, crowd: 6 });
});

test('sampel kurang dari 3 -> data belum memadai, bukan skor', () => {
  const res = computeNugasScore({ now: NOW, measurements: [m(8, 10), m(6, 10)] });
  assert.equal(res.status, 'insufficient');
  assert.equal(res.score, null);
  assert.equal(res.sample_count, 2);
});

test('data simulasi tidak dihitung', () => {
  const res = computeNugasScore({
    now: NOW,
    measurements: [m(8, 10), m(6, 10), m(9, 10, 0, true), m(9, 10, 0, true), m(9, 10, 0, true)],
  });
  assert.equal(res.status, 'insufficient');
  assert.equal(res.sample_count, 2);
});

test('tanpa laporan: bobot dinormalisasi ke komponen yang ada', () => {
  // Tenang 7, Internet 10; bobot 0,35 dan 0,30 dinormalisasi dengan pembagi 0,65.
  // Skor = (0,35*7 + 0,30*10) / 0,65 = 5,45 / 0,65 = 8,385 -> 8,4
  const res = computeNugasScore({ now: NOW, measurements: [m(8, 10), m(6, 10), m(7, 10)] });
  assert.equal(res.score, 8.4);
  assert.equal(res.components.outlets, null);
  assert.equal(res.components.crowd, null);
  assert.deepEqual(res.weights_used, { quiet: 0.54, internet: 0.46 });
});

test('data lama berbobot lebih rendah', () => {
  // Tenang: (1*10 + 1*10 + 0,5*0) / (1 + 1 + 0,5) = 20 / 2,5 = 8; Internet 10
  // Skor = (0,35*8 + 0,30*10) / 0,65 = 5,8 / 0,65 = 8,923 -> 8,9
  const res = computeNugasScore({ now: NOW, measurements: [m(10, 10, 0), m(10, 10, 1), m(0, 10, 60)] });
  assert.equal(res.score, 8.9);
});

test('outlier dibuang bila sampel >= 5', () => {
  // Tenang [7; 7,5; 6,5; 7; 7,2; 0]: median 7, MAD 0,35, nilai 0 -> z = 13,5 > 3,5 -> dibuang.
  // Rata-rata sisa = (7 + 7,5 + 6,5 + 7 + 7,2) / 5 = 7,04; Internet 10.
  // Skor = (0,35*7,04 + 0,30*10) / 0,65 = 5,464 / 0,65 = 8,406 -> 8,4
  const res = computeNugasScore({
    now: NOW,
    measurements: [m(7, 10), m(7.5, 10), m(6.5, 10), m(7, 10), m(7.2, 10), m(0, 10)],
  });
  assert.equal(res.outliers_dropped, 1);
  assert.equal(res.score, 8.4);
});

test('nilai laporan di luar pemetaan diabaikan', () => {
  const res = computeNugasScore({
    now: NOW,
    measurements: [m(8, 10), m(6, 10), m(7, 10)],
    reports: [r('crowd', 9)],
  });
  assert.equal(res.components.crowd, null);
  assert.equal(res.report_counts.crowd, 0);
});
