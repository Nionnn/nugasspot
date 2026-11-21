// Migrasi tabel measurements. Aman dijalankan berulang (idempotent).
// Jalankan dari folder backend: node scripts/migrate-measurements.js
require('dotenv').config({ quiet: true });
const pool = require('../db');

const q = (name) => '`' + name + '`';
const sqlStr = (s) => "'" + String(s).replace(/'/g, "''") + "'";

async function main() {
  const [[{ db }]] = await pool.query('SELECT DATABASE() AS db');
  console.log('Database:', db);

  const load = async () => {
    const [rows] = await pool.query(
      `SELECT COLUMN_NAME AS name, COLUMN_TYPE AS type, IS_NULLABLE AS nullable,
              COLUMN_DEFAULT AS def
       FROM information_schema.COLUMNS
       WHERE TABLE_SCHEMA = ? AND TABLE_NAME = 'measurements'`,
      [db]
    );
    const map = {};
    rows.forEach((r) => (map[r.name] = r));
    return map;
  };

  let cols = await load();
  if (!Object.keys(cols).length) {
    throw new Error('Tabel measurements tidak ditemukan di database ' + db);
  }

  const changes = [];
  const run = async (label, sql) => {
    await pool.query(sql);
    changes.push(label);
  };

  // 1. Kolom baru
  const add = [
    ['noise_score', 'DECIMAL(5,2) NULL'],
    ['internet_score', 'DECIMAL(5,2) NULL'],
    ['validation_reason', 'VARCHAR(255) NULL'],
    ['is_simulated', 'TINYINT(1) NOT NULL DEFAULT 0'],
  ];
  for (const [name, def] of add) {
    if (!cols[name]) await run('Tambah kolom ' + name, `ALTER TABLE measurements ADD COLUMN ${q(name)} ${def}`);
  }

  // 2. validation_status: pastikan enum memuat nilai yang dipakai kode
  const vs = cols.validation_status;
  if (vs && /^enum/i.test(vs.type)) {
    const have = [...vs.type.matchAll(/'((?:[^']|'')*)'/g)].map((m) => m[1].replace(/''/g, "'"));
    const need = ['valid', 'rejected_distance', 'rejected_accuracy'];
    const missing = need.filter((v) => !have.includes(v));
    if (missing.length) {
      const all = [...have, ...missing];
      const def = vs.def !== null && vs.def !== undefined ? ` DEFAULT ${sqlStr(vs.def)}` : '';
      await run(
        'validation_status +' + missing.join(','),
        `ALTER TABLE measurements MODIFY ${q('validation_status')} ENUM(${all.map(sqlStr).join(',')}) ${
          vs.nullable === 'YES' ? 'NULL' : 'NOT NULL'
        }${def}`
      );
    }
  } else if (vs) {
    console.log('Peringatan: validation_status bukan ENUM (' + vs.type + '), dilewati.');
  }

  // 3. Lebarkan kolom angka supaya nilai ekstrem tidak memicu error 500
  const widen = [
    ['gps_accuracy_m', 'DECIMAL(7,1)'],
    ['distance_m', 'DECIMAL(9,1)'],
  ];
  for (const [name, type] of widen) {
    const c = cols[name];
    if (c && c.type.toLowerCase() !== type.toLowerCase()) {
      await run(
        `${name}: ${c.type} -> ${type}`,
        `ALTER TABLE measurements MODIFY ${q(name)} ${type} ${c.nullable === 'YES' ? 'NULL' : 'NOT NULL'}`
      );
    }
  }

  // 4. moderation_status default 'active', device_info boleh kosong
  const ms = cols.moderation_status;
  if (ms && ms.def !== 'active') {
    const okEnum = !/^enum/i.test(ms.type) || /'active'/.test(ms.type);
    if (okEnum) {
      await run(
        'moderation_status default active',
        `ALTER TABLE measurements MODIFY ${q('moderation_status')} ${ms.type} ${
          ms.nullable === 'YES' ? 'NULL' : 'NOT NULL'
        } DEFAULT 'active'`
      );
    } else {
      console.log("Peringatan: enum moderation_status tidak punya 'active', dilewati.");
    }
  }
  const di = cols.device_info;
  if (di && di.nullable === 'NO') {
    await run('device_info boleh NULL', `ALTER TABLE measurements MODIFY ${q('device_info')} ${di.type} NULL`);
  }

  console.log(changes.length ? 'Perubahan:\n- ' + changes.join('\n- ') : 'Perubahan: tidak ada (sudah mutakhir)');
  cols = await load();
  console.log('\nKolom sekarang:');
  Object.values(cols).forEach((c) =>
    console.log(`  ${c.name.padEnd(18)} ${c.type}  ${c.nullable === 'YES' ? 'NULL' : 'NOT NULL'}  default=${c.def}`)
  );
}

main()
  .catch((err) => {
    console.error('Migrasi gagal:', err.message);
    process.exitCode = 1;
  })
  .finally(() => pool.end());
