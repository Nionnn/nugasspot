# Pengukuran dan Validasi GPS (Minggu 3, v0.3-measurement)

Dokumen ini menutup keputusan bagian 19 briefing yang terkait pengukuran. Semua nilai adalah **rancangan awal** dan boleh dikalibrasi ulang setelah uji lapangan di 3-5 lokasi.

## Keputusan

| Topik | Keputusan | Catatan |
|---|---|---|
| Radius GPS | `places.validation_radius_m` (default 100 m) | Diperiksa di backend dengan rumus Haversine. |
| Akurasi GPS minimum | 50 m (`MAX_ACCURACY_M` di `.env`, opsional) | `accuracy_m` wajib dikirim klien. Di atas batas: ditolak. |
| Noise meter | Estimasi dB dari mikrofon, diperlakukan sebagai **indikator relatif** | Tidak terkalibrasi. Sampling 10 detik, klien mengirim rata-rata. Audio mentah tidak disimpan. |
| Speed test | Server publik Cloudflare (`https://speed.cloudflare.com/__down`), diakses langsung oleh aplikasi | Download 4 koneksi paralel selama maks. 7 detik (1 detik pertama dibuang, batas 80 MB) dan ping (median 5 sampel setelah 1 pemanasan). Upload tidak dihitung. Token login tidak dikirim ke server ini. |
| Peta | OpenStreetMap lewat `flutter_map` | Tanpa API key. Patuhi OSM Tile Usage Policy. |
| Data simulasi | Field `is_simulated` | Untuk demo di emulator. Wajib diberi label dan tidak dihitung pada skor (Minggu 4). |

### Perubahan pada v1.1: speed test ke server publik

Pada v0.3 sampai v1.0, speed test memakai endpoint backend sendiri. Selama backend berjalan di laptop, yang terukur adalah kecepatan Wi-Fi antara HP dan laptop, bukan kecepatan internet tempat tersebut. Karena judul aplikasi menyebut kecepatan internet, sejak v1.1 download dan ping diukur ke server speed test publik. Hasilnya lalu dikirim ke backend lewat `POST /places/:id/measurements`, tanpa perubahan format.

Data pengukuran sebelum v1.1 (diukur ke laptop) tidak sebanding dan tidak boleh dipakai sebagai data lapangan. Hapus atau abaikan sebelum pengambilan data kafe.

Keterbatasan yang tetap berlaku:

- Hasil memerlukan koneksi ke internet global. Tanpa itu, speed test gagal dengan pesan yang jelas dan pengukuran tidak dikirim.
- Mengukur jalur HP sampai server Cloudflare terdekat, bukan seluruh internet. Ini cocok untuk membandingkan kenyamanan antar tempat, tetapi bukan pengujian kapasitas ISP.
- Waktu download mencakup latensi permintaan, jadi hasilnya sedikit lebih rendah dari kecepatan murni. Pemanasan 1 detik dibuang agar TCP keluar dari fase awal yang lambat; di atas 25 Mbps skor internet sudah mentok di 10, sehingga selisih kecil tidak berpengaruh.
- Memakai kuota hingga 80 MB per pengukuran (lebih sedikit di koneksi lambat).
- Endpoint `/speedtest/*` di backend dipertahankan, tetapi tidak dipakai aplikasi.

### Perubahan pada v1.2: download paralel

Uji lapangan di Kedai Moncer menunjukkan aplikasi (satu koneksi, 5 MB) membaca 30,2 Mbps, sedangkan Fast.com 190 Mbps dan Speedtest 258,85 Mbps. Penyebabnya diduga satu koneksi pendek yang tidak sempat keluar dari TCP slow start. Sejak v1.2 download memakai 4 koneksi paralel dengan jendela ukur tetap, tanpa menghitung 1 detik pertama. Format kirim ke backend tidak berubah.

Keterbatasan: angka tetap bukan angka Fast.com (server, jumlah koneksi, dan cara hitung berbeda), jadi catat pembanding di tiap kafe. Data uji bisa mencapai 80 MB per pengukuran di koneksi sangat cepat. Pengukuran v1.1 (satu koneksi) meremehkan koneksi cepat dan tidak sebanding dengan v1.2; pensiunkan sebelum pengambilan data resmi.

## Normalisasi (0-10, makin tinggi makin nyaman)

- **Tenang**: 35 dB atau kurang = 10, 85 dB atau lebih = 0, linear di antaranya.
- **Internet** = 0,7 x skor download + 0,3 x skor ping.
  - Download: 0 Mbps = 0, 25 Mbps atau lebih = 10, linear.
  - Ping: 30 ms atau kurang = 10, 300 ms atau lebih = 0, linear.

Nilai mentah (`noise_db`, `download_mbps`, `ping_ms`) disimpan terpisah dari nilai ternormalisasi (`noise_score`, `internet_score`) sehingga aturan bisa diubah tanpa kehilangan data. Agregasi menjadi Skor Nugas dijelaskan di `docs/nugas-score.md`.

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

1. `cd backend && node scripts/migrate-measurements.js` (sekali, pada database lama).
2. Rute pengukuran sudah terpasang di `index.js`; cukup `npm run dev`.
3. Impor `docs/postman/nugasspot_measurements.postman_collection.json`, isi `adminPassword`, jalankan **Run collection**.
