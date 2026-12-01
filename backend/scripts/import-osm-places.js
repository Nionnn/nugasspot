// Impor tempat belajar (kafe, perpustakaan, coworking) di Surabaya dari OpenStreetMap.
// Jalankan dari folder backend (butuh Node 18+ dan internet):
//   node scripts/import-osm-places.js --dry-run   # hanya hitung & tampilkan contoh, tidak menulis
//   node scripts/import-osm-places.js             # impor ke database
//   node scripts/import-osm-places.js --limit=150 # batasi jumlah
// Aman dijalankan berulang: tempat yang sudah ada (osm_id sama) dilewati.
// Data © OpenStreetMap contributors (lisensi ODbL): cantumkan atribusi di README/aplikasi.
require('dotenv').config();
const pool = require('../db');

// selatan,barat,utara,timur — perkiraan kotak Surabaya
const BBOX = '-7.345,112.60,-7.18,112.84';
const ENDPOINTS = [
  'https://overpass-api.de/api/interpreter',
  'https://overpass.kumi.systems/api/interpreter',
];
const QUERY = `[out:json][timeout:90];
(
  nwr["amenity"="cafe"](${BBOX});
  nwr["amenity"="library"](${BBOX});
  nwr["office"="coworking"](${BBOX});
  nwr["amenity"="coworking_space"](${BBOX});
);
out center tags;`;

const NOTE =
  'Data tempat dari OpenStreetMap (© OpenStreetMap contributors). Belum ada pengukuran.';

async function fetchOverpass() {
  let lastErr;
  for (const url of ENDPOINTS) {
    try {
      const res = await fetch(url, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded',
          'User-Agent': 'NugasSpot-student-project/1.0',
        },
        body: 'data=' + encodeURIComponent(QUERY),
      });
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      const json = await res.json();
      return json.elements || [];
    } catch (e) {
      lastErr = e;
      console.warn(`Gagal di ${url}: ${e.message}`);
    }
  }
  throw lastErr;
}

function buildAddress(t) {
  if (t['addr:full']) return t['addr:full'];
  const street = [t['addr:street'], t['addr:housenumber']].filter(Boolean).join(' ');
  const parts = [
    street,
    t['addr:suburb'] || t['addr:neighbourhood'] || t['addr:district'],
    t['addr:city'] || (street ? 'Surabaya' : ''),
  ].filter(Boolean);
  return parts.length ? parts.join(', ') : 'Alamat belum tercatat, Surabaya';
}

// Hanya format sederhana ("08:00-22:00" atau "Mo-Su 08:00-22:00"); selain itu dikosongkan.
function parseHours(s) {
  if (!s) return [null, null];
  const m = String(s).trim().match(/^(?:Mo-Su\s+)?(\d{1,2}:\d{2})\s*-\s*(\d{1,2}:\d{2})$/);
  if (!m) return [null, null];
  const pad = (x) => x.padStart(5, '0');
  return [pad(m[1]), pad(m[2])];
}

function toRow(el) {
  const t = el.tags || {};
  const name = (t.name || '').trim();
  if (!name) return null;
  const lat = el.lat ?? (el.center && el.center.lat);
  const lng = el.lon ?? (el.center && el.center.lon);
  if (lat == null || lng == null) return null;
  const [open, close] = parseHours(t.opening_hours);
  return {
    osmId: `${el.type}/${el.id}`,
    name: name.slice(0, 150),
    address: buildAddress(t).slice(0, 255),
    lat: Number(lat.toFixed(6)),
    lng: Number(lng.toFixed(6)),
    open,
    close,
  };
}

// Menambah kolom source & osm_id bila belum ada (idempoten).
async function ensureColumns() {
  const [cols] = await pool.query(
    `SELECT COLUMN_NAME AS name FROM information_schema.COLUMNS
     WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'places'
       AND COLUMN_NAME IN ('source', 'osm_id')`
  );
  const have = new Set(cols.map((c) => c.name));
  if (!have.has('source')) {
    await pool.query(
      "ALTER TABLE places ADD COLUMN source VARCHAR(20) NOT NULL DEFAULT 'user' AFTER description"
    );
  }
  if (!have.has('osm_id')) {
    await pool.query(
      'ALTER TABLE places ADD COLUMN osm_id VARCHAR(30) NULL, ADD UNIQUE KEY uq_places_osm_id (osm_id)'
    );
  }
}

async function main() {
  const dry = process.argv.includes('--dry-run');
  const limitArg = process.argv.find((a) => a.startsWith('--limit='));
  const limit = limitArg ? parseInt(limitArg.split('=')[1], 10) : Infinity;

  console.log('Mengambil data dari OpenStreetMap (Overpass)...');
  const elements = await fetchOverpass();
  const seen = new Set();
  let rows = [];
  for (const el of elements) {
    const r = toRow(el);
    if (!r || seen.has(r.osmId)) continue;
    seen.add(r.osmId);
    rows.push(r);
  }
  rows = rows.slice(0, limit);
  console.log(`Ditemukan ${elements.length} objek; ${rows.length} bernama dan berkoordinat.`);

  if (dry) {
    console.log('Contoh 10 pertama (dry-run, tidak ada yang ditulis):');
    rows.slice(0, 10).forEach((r) => console.log(`- ${r.name} | ${r.address} | ${r.lat}, ${r.lng}`));
    return;
  }

  await ensureColumns();
  const [admins] = await pool.query(
    "SELECT id FROM users WHERE role = 'admin' AND is_active = 1 ORDER BY id LIMIT 1"
  );
  if (!admins[0]) {
    throw new Error('Belum ada akun admin. Jalankan dulu: node scripts/seed-admin.js');
  }
  const adminId = admins[0].id;

  const [existing] = await pool.query('SELECT osm_id FROM places WHERE osm_id IS NOT NULL');
  const have = new Set(existing.map((r) => r.osm_id));
  const fresh = rows.filter((r) => !have.has(r.osmId));

  for (let i = 0; i < fresh.length; i += 100) {
    const chunk = fresh
      .slice(i, i + 100)
      .map((r) => [
        r.name, r.address, NOTE, 'osm', r.osmId, r.lat, r.lng,
        r.open, r.close, 'verified', adminId,
      ]);
    await pool.query(
      `INSERT INTO places (name, address, description, source, osm_id, latitude, longitude,
         open_time, close_time, verification_status, created_by)
       VALUES ?`,
      [chunk]
    );
  }
  console.log(`Selesai. ${fresh.length} tempat ditambahkan, ${rows.length - fresh.length} sudah ada.`);
}

if (require.main === module) {
  main()
    .then(() => process.exit(0))
    .catch((err) => {
      console.error('Gagal:', err.message);
      process.exit(1);
    });
}

module.exports = { toRow, parseHours, buildAddress };
