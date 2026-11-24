# NugasSpot

Aplikasi mobile untuk menemukan tempat belajar berdasarkan kondisi nyata: kebisingan, kecepatan internet, stopkontak, dan keramaian. Data dikumpulkan lewat pengukuran perangkat yang divalidasi GPS, lalu digabung menjadi **Skor Nugas** (0-10).

Tiga peran: **Mahasiswa**, **Pemilik Tempat**, dan **Admin**.

## Teknologi

| Lapisan | Teknologi |
|---|---|
| Mobile | Flutter (Material 3), paket `http`, `geolocator`, `flutter_map` |
| Backend | Node.js + Express 5, REST API, JWT |
| Database | MySQL (`mysql2`) |

## Struktur

```
backend/   API Express (routes/, services/, middleware/, scripts/, db/schema.sql)
mobile/    Aplikasi Flutter (lib/screens, lib/services, lib/widgets)
docs/      Briefing, ERD, dokumen API (docs/api-documentation.md), koleksi Postman
```

## Menjalankan backend

```bash
cd backend
npm install
cp .env.example .env        # lalu isi DB_PASSWORD dan JWT_SECRET
mysql -u <user> -p <nama_db> < db/schema.sql
node scripts/seed-admin.js  # akun admin
node scripts/seed-places.js # tempat contoh
npm run dev                 # nodemon, http://localhost:3000
```

Pengecekan cepat: `GET http://localhost:3000/api/v1/health` dan `/api/v1/health/db`.

Isi `.env`:

| Variabel | Keterangan |
|---|---|
| `PORT` | Port server (default 3000) |
| `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD` | Koneksi MySQL |
| `JWT_SECRET` | Rahasia penanda token. Buat dengan `node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"` |
| `JWT_EXPIRES_IN` | Masa berlaku token (default 7d) |

## Menjalankan mobile

```bash
cd mobile
flutter pub get
flutter run -d chrome --web-port=58787
```

Untuk iPhone (perangkat nyata), arahkan ke IP komputer yang menjalankan backend:

```bash
flutter run --release -d <id-perangkat> --dart-define=API_HOST=<IP-komputer>
```

Komputer dan iPhone harus berada di jaringan Wi-Fi yang sama.

## Akun uji (khusus lingkungan lokal)

| Peran | Email | Password |
|---|---|---|
| Mahasiswa | mahasiswa.postman@example.com | passwordUji123 |
| Admin | admin@nugasspot.test | admin2005 |
| Pemilik | owner@nugasspot.test | admin2005 (dibuat oleh `scripts/seed-owner.js`) |

## Aturan penting

- **Validasi GPS**: pengukuran dan laporan harus berada dalam radius tempat (`validation_radius_m`, default 100 m) dengan akurasi GPS maksimal 50 m. Pengukuran di luar radius atau dengan akurasi buruk ditolak (`rejected_distance`, `rejected_accuracy`), sedangkan laporan di luar radius disimpan sebagai `out_of_radius`. Keduanya tidak memengaruhi skor.
- **Skor Nugas** = 0,35 ketenangan + 0,30 internet + 0,20 stopkontak + 0,15 keramaian. Dibutuhkan minimal 3 pengukuran valid. Data lama berbobot lebih kecil, outlier dibuang dengan metode MAD (minimal 5 sampel), dan bobot dinormalisasi bila ada komponen kosong.
- **Laporan** stopkontak/keramaian dibatasi satu kali per 30 menit untuk kombinasi pengguna, tempat, dan tipe.
- **Klaim tempat**: pemilik mengajukan klaim dengan bukti, admin menyetujui atau menolak. Pemilik yang disetujui dapat mengubah deskripsi dan jam operasional tempatnya, serta melihat statistik ringkas.
- Otorisasi diperiksa di backend (middleware `authenticate` dan `requireRole`), bukan hanya disembunyikan di UI.

## Pengujian

Skrip tes berada di `backend/scripts` dan memakai `curl`. Jalankan saat server hidup.

| Skrip | Cakupan | Hasil terakhir |
|---|---|---|
| `test-reports.sh` | Laporan fasilitas dan moderasi | 13/13 |
| `test-favorites.sh` | Favorit | 11/11 |
| `test-admin.sh` | Daftar laporan admin | lolos |
| `test-owner.sh` | Klaim tempat dan dashboard owner | 15/15 |
| `test-owner-edit.sh` | Edit info tempat oleh owner | 10/10 |

Contoh:

```bash
cd backend
PLACE_ID=1 node scripts/seed-owner.js          # reset klaim tempat uji
PLACE_ID=1 bash scripts/test-owner.sh
PLACE_ID=1 bash scripts/test-owner-edit.sh
PLACE_ID=1 LAT=-7.2756 LNG=112.7494 \
  S_EMAIL=mahasiswa.postman@example.com S_PASS=passwordUji123 \
  A_EMAIL=admin@nugasspot.test A_PASS=admin2005 \
  bash scripts/test-favorites.sh
```

## Keterbatasan

- Mikrofon ponsel bukan alat ukur terkalibrasi. Nilai dB adalah **estimasi/indikator relatif** antar lokasi dan perangkat.
- Speed test memakai kuota data dan dipengaruhi kondisi jaringan serta server.
- Skor Nugas adalah alat bantu keputusan, bukan klaim ilmiah mutlak.

## Dokumentasi lain

- Daftar endpoint: [`docs/api-documentation.md`](docs/api-documentation.md)
- Skema database: [`backend/db/schema.sql`](backend/db/schema.sql)
- ERD dan catatan pengukuran: `docs/erd.md`, `docs/measurement.md`
