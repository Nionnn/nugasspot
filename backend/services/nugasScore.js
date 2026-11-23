// Skor Nugas: agregasi skor tempat dari pengukuran dan laporan.
// Fungsi di sini murni (tanpa akses database) supaya mudah diuji dengan hitungan manual.
// Aturan lengkap didokumentasikan di docs/nugas-score.md.
//
// Skor Nugas = 0,35 Tenang + 0,30 Internet + 0,20 Stopkontak + 0,15 Keramaian (skala 0-10)

const WEIGHTS = { quiet: 0.35, internet: 0.3, outlets: 0.2, crowd: 0.15 };

// Ambang minimum pengukuran valid (bukan simulasi) sebelum skor dipublikasikan.
const MIN_MEASUREMENTS = 3;

// Bobot usia data: data baru berbobot penuh, data lama makin kecil.
const AGE_WEIGHTS = [
  { maxDays: 30, weight: 1.0 },
  { maxDays: 90, weight: 0.5 },
  { maxDays: Infinity, weight: 0.25 },
];

// Outlier hanya dicek bila sampel >= 5, memakai modified z-score (median dan MAD).
const OUTLIER_MIN_SAMPLES = 5;
const OUTLIER_Z = 3.5;

// Konversi nilai laporan (kolom reports.value) ke skor kenyamanan 0-10.
const OUTLETS_SCORE = { 1: 0, 2: 5, 3: 10 }; // 1 tidak ada, 2 sedikit, 3 banyak
const CROWD_SCORE = { 1: 10, 2: 6, 3: 3 }; // 1 sepi, 2 sedang, 3 ramai

const DAY_MS = 24 * 60 * 60 * 1000;
const round1 = (v) => Math.round(v * 10) / 10;
const round2 = (v) => Math.round(v * 100) / 100;

function ageWeight(date, now) {
  const days = Math.max(0, (now - new Date(date).getTime()) / DAY_MS);
  return AGE_WEIGHTS.find((a) => days <= a.maxDays).weight;
}

function median(sorted) {
  const n = sorted.length;
  const mid = Math.floor(n / 2);
  return n % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

// Mengembalikan item yang lolos (bukan outlier). Nilai dibaca lewat getValue.
function dropOutliers(items, getValue) {
  if (items.length < OUTLIER_MIN_SAMPLES) return { kept: items, dropped: 0 };
  const values = items.map(getValue).sort((a, b) => a - b);
  const med = median(values);
  const mad = median(values.map((v) => Math.abs(v - med)).sort((a, b) => a - b));
  if (mad === 0) return { kept: items, dropped: 0 }; // data seragam, tidak ada outlier
  const kept = items.filter((it) => (0.6745 * Math.abs(getValue(it) - med)) / mad <= OUTLIER_Z);
  return { kept, dropped: items.length - kept.length };
}

function weightedMean(items, getValue, getDate, now) {
  let sum = 0;
  let wsum = 0;
  for (const it of items) {
    const w = ageWeight(getDate(it), now);
    sum += w * getValue(it);
    wsum += w;
  }
  return wsum === 0 ? null : sum / wsum;
}

// measurements: baris valid dan aktif, dengan { noise_score, internet_score, measured_at, is_simulated }
// reports: baris yang sudah disetujui, dengan { type, value, reported_at }
function computeNugasScore({ measurements = [], reports = [], now = Date.now() }) {
  const real = measurements.filter(
    (m) => !m.is_simulated && m.noise_score !== null && m.internet_score !== null
  );
  const sampleCount = real.length;

  const base = {
    score: null,
    status: 'insufficient',
    sample_count: sampleCount,
    min_samples: MIN_MEASUREMENTS,
    components: { quiet: null, internet: null, outlets: null, crowd: null },
    weights_used: null,
    outliers_dropped: 0,
    report_counts: { outlets: 0, crowd: 0 },
  };
  if (sampleCount < MIN_MEASUREMENTS) return base;

  const q = dropOutliers(real, (m) => Number(m.noise_score));
  const i = dropOutliers(real, (m) => Number(m.internet_score));
  const quiet = weightedMean(q.kept, (m) => Number(m.noise_score), (m) => m.measured_at, now);
  const internet = weightedMean(i.kept, (m) => Number(m.internet_score), (m) => m.measured_at, now);

  const reportScore = (type, map) => {
    const rows = reports.filter((r) => r.type === type && map[r.value] !== undefined);
    if (!rows.length) return { score: null, count: 0 };
    return {
      score: weightedMean(rows, (r) => map[r.value], (r) => r.reported_at, now),
      count: rows.length,
    };
  };
  const outlets = reportScore('outlets', OUTLETS_SCORE);
  const crowd = reportScore('crowd', CROWD_SCORE);

  const comps = { quiet, internet, outlets: outlets.score, crowd: crowd.score };

  // Komponen yang belum punya data dikeluarkan, lalu bobot sisanya dinormalisasi
  // agar skor tidak tertarik ke angka 0 karena data laporan belum ada.
  const used = Object.keys(comps).filter((k) => comps[k] !== null);
  const totalW = used.reduce((s, k) => s + WEIGHTS[k], 0);
  const score = used.reduce((s, k) => s + (WEIGHTS[k] / totalW) * comps[k], 0);

  const weightsUsed = {};
  for (const k of used) weightsUsed[k] = round2(WEIGHTS[k] / totalW);

  return {
    score: round1(score),
    status: 'ok',
    sample_count: sampleCount,
    min_samples: MIN_MEASUREMENTS,
    components: Object.fromEntries(
      Object.entries(comps).map(([k, v]) => [k, v === null ? null : round1(v)])
    ),
    weights_used: weightsUsed,
    outliers_dropped: q.dropped + i.dropped,
    report_counts: { outlets: outlets.count, crowd: crowd.count },
  };
}

module.exports = {
  computeNugasScore,
  WEIGHTS,
  MIN_MEASUREMENTS,
  OUTLETS_SCORE,
  CROWD_SCORE,
};
