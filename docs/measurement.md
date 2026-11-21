# Pengukuran dan Validasi GPS (Minggu 3, v0.3-measurement)

Dokumen ini menutup keputusan bagian 19 briefing yang terkait pengukuran. Semua nilai adalah **rancangan awal** dan boleh dikalibrasi ulang setelah uji lapangan di 3-5 lokasi.

## Keputusan

| Topik | Keputusan | Catatan |
|---|---|---|
| Radius GPS | `places.validation_radius_m` (default 100 m) | Diperiksa di backend dengan rumus Haversine. |
| Akurasi GPS minimum | 50 m (`MAX_ACCURACY_M` di `.env`, opsional) | `accuracy_m` wajib dikirim klien. Di atas batas: ditolak. |
| Noise meter | Estimasi dB dari mikrofon, diperlakukan sebagai **indikator relatif** | Tidak terkalibrasi. Sampling 10 detik, klien mengirim rata-rata. Audio mentah tidak disimpan. |
| Speed test | Endpoint backend sendiri: `GET /speedtest/ping` dan `GET /speedtest/payload` | Payload acak 2 MB (maks 5 MB). Metrik: download (Mbps) dan ping (ms). Upload tidak dihitung. |
| Peta | OpenStreetMap lewat `flutter_map` | Tanpa API key. Patuhi OSM Tile Usage Policy. |
| Data simulasi | Field `is_simulated` | Untuk demo di emulator. Wajib diberi label dan tidak dihitung pada skor (Minggu 4). |

Keterbatasan: speed test mengukur koneksi ke server NugasSpot, bukan ke internet umum. Selama server berjalan lokal, hasilnya mencerminkan jaringan Wi-Fi tempat itu ke laptop pengembang. Catat ini di artikel.

## Normalisasi (0-10, makin tinggi makin nyaman)

- **Tenang**: 35 dB atau kurang = 10, 85 dB atau lebih = 0, linear di antaranya.
- **Internet** = 0,7 x skor download + 0,3 x skor ping.
  - Download: 0 Mbps = 0, 25 Mbps atau lebih = 10, linear.
  - Ping: 30 ms atau kurang = 10, 300 ms atau lebih = 0, linear.

Nilai mentah (`noise_db`, `download_mbps`, `ping_ms`) disimpan terpisah dari nilai ternormalisasi (`noise_score`, `internet_score`) sehingga aturan bisa diubah tanpa kehilangan data. Agregasi menjadi Skor Nugas dikerjakan di Minggu 4.

## Validasi

Urutan pemeriksaan pada `POST /places/:id/measurements`:

1. Input valid, jika tidak 422.
2. Tempat ada dan aktif, jika tidak 404.
3. Tempat berstatus `verified`, jika tidak 409.
4. Akurasi GPS tidak melebihi batas, jika tidak 422 dengan `rejected_accuracy`.
5. Jarak Haversine tidak melebihi radius, jika tidak 422 dengan `rejected_distance`.

Pengukuran yang ditolak pada langkah 4 dan 5 tetap disimpan beserta alasannya agar dapat diaudit. Pisahkan status validasi GPS dari status moderasi laporan (Minggu 4). `measured_at` harus dalam 15 menit terakhir.

## Endpoint

| Method | Path | Role | Respons |
|---|---|---|---|
| POST | `/places/:id/measurements` | Mahasiswa | 201 / 422 / 404 / 409 / 403 / 401 |
| GET | `/places/:id/measurements` | Mahasiswa (hanya valid), Admin (semua) | 200 |
| GET | `/speedtest/ping` | Semua role login | 200 |
| GET | `/speedtest/payload?bytes=` | Semua role login | 200 / 422 |

Body `POST /places/:id/measurements`:

```json
{
  "noise_db": 48.5,
  "download_mbps": 18.4,
  "ping_ms": 42,
  "latitude": -7.2756,
  "longitude": 112.7494,
  "accuracy_m": 12,
  "measured_at": "2026-11-21T10:00:00Z",
  "is_simulated": false
}
```

`measured_at` dan `is_simulated` opsional.

## Menjalankan

1. `cd backend && node scripts/migrate-measurements.js`
2. Tambahkan `app.use('/api/v1', require('./routes/measurements'));` di `index.js`, di bawah baris yang memasang `routes/places`, lalu restart `node index.js`.
3. Impor `docs/postman/nugasspot_measurements.postman_collection.json`, isi `adminPassword`, jalankan **Run collection**.
