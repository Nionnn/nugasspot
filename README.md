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
| `ADMIN_EMAIL`, `ADMIN_PASSWORD` | Hanya untuk `scripts/seed-admin.js` (password minimal 8 karakter) |
| `MAX_ACCURACY_M`, `LOGIN_FAIL_LIMIT`, `REGISTER_LIMIT` | Opsional: batas akurasi GPS (50), login gagal per 15 menit (10), pendaftaran per jam (20) |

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

## Server online (Railway)

Backend dan MySQL berjalan di Railway: `https://nugasspot-production.up.railway.app` (cek: `/api/v1/health`). Akses publik database dimatikan; server memakai jalur internal Railway. Aplikasi di HP dibangun dengan alamat ini:

```bash
cd mobile
flutter run --release --dart-define=API_URL=https://nugasspot-production.up.railway.app
```

Database online terpisah dari database lokal. Akun, tempat, dan pengukuran di keduanya tidak saling terbawa. Trial Railway terbatas sekitar 30 hari sejak 2 Desember 2026.

## Akun uji

Akun admin dibuat oleh `scripts/seed-admin.js` dari `ADMIN_EMAIL` dan `ADMIN_PASSWORD` di `.env`. Akun owner uji dibuat oleh `scripts/seed-owner.js` dengan password yang sama dengan akun admin. Akun mahasiswa uji dibuat oleh `scripts/seed-student.js` (`STUDENT_EMAIL`, `STUDENT_PASSWORD`). Password tidak ditulis di repository; simpan di `.env` dan jangan dipakai ulang di layanan lain.

**Lokal dan online berbeda.** Tabel di bawah berlaku untuk database lokal. Di server online hanya akun admin dan akun yang didaftarkan lewat aplikasi yang ada; `mahasiswa.postman@example.com` tidak otomatis tersedia di sana. Cara termudah: daftar akun mahasiswa baru lewat layar daftar di aplikasi (email tidak diverifikasi pada versi ini).

| Peran | Email | Password |
|---|---|---|
| Mahasiswa | mahasiswa.postman@example.com | akun uji lokal: `scripts/seed-student.js`, atau daftar lewat aplikasi/Postman |
| Admin | sesuai `ADMIN_EMAIL` | sesuai `ADMIN_PASSWORD` |
| Pemilik | owner@nugasspot.test | sama dengan admin (dibuat oleh `scripts/seed-owner.js`) |

## Aturan penting

- **Validasi GPS**: pengukuran dan laporan harus berada dalam radius tempat (`validation_radius_m`, default 100 m) dengan akurasi GPS maksimal 50 m. Pengukuran di luar radius atau dengan akurasi buruk ditolak (`rejected_distance`, `rejected_accuracy`), sedangkan laporan di luar radius disimpan sebagai `out_of_radius`. Keduanya tidak memengaruhi skor.
- **Skor Nugas** = 0,35 ketenangan + 0,30 internet + 0,20 stopkontak + 0,15 keramaian. Dibutuhkan minimal 3 pengukuran valid. Data lama berbobot lebih kecil, outlier dibuang dengan metode MAD (minimal 5 sampel), dan bobot dinormalisasi bila ada komponen kosong.
- **Speed test** (v1.2) mengukur download dengan 4 koneksi paralel selama maksimal 7 detik (1 detik pertama dibuang, batas 80 MB) dan ping ke server publik Cloudflare langsung dari HP, sehingga yang terukur adalah koneksi internet tempat tersebut, bukan jaringan ke laptop pengembang. Token login tidak dikirim ke server itu. Rincian dan keterbatasannya ada di `docs/measurement.md`.
- **Laporan** stopkontak/keramaian dibatasi satu kali per 30 menit untuk kombinasi pengguna, tempat, dan tipe.
- **Klaim tempat**: pemilik mengajukan klaim dengan bukti, admin menyetujui atau menolak. Pemilik yang disetujui dapat mengubah deskripsi dan jam operasional tempatnya, serta melihat statistik ringkas.
- Otorisasi diperiksa di backend (middleware `authenticate` dan `requireRole`), bukan hanya disembunyikan di UI. `authenticate` memuat peran terbaru dari database dan menolak akun nonaktif. Login gagal dibatasi 10 kali per 15 menit per IP.

## Pengujian

**Tes unit** (tanpa database, `cd backend && npm test`): perhitungan Skor Nugas, middleware autentikasi (token rusak/kedaluwarsa, akun nonaktif, peran dari database), dan pembatasan login.

**Skrip integrasi** berada di `backend/scripts` dan memakai `curl`. Jalankan saat server hidup. Password tidak punya nilai bawaan; isi lewat variabel lingkungan.

| Skrip | Cakupan | Hasil terakhir |
|---|---|---|
| `test-reports.sh` | Laporan fasilitas dan moderasi | 13/13 |
| `test-favorites.sh` | Favorit | 11/11 |
| `test-admin.sh` | Daftar laporan admin | lolos |
| `test-owner.sh` | Klaim tempat dan dashboard owner | 15/15 |
| `test-owner-edit.sh` | Edit info tempat oleh owner | 10/10 |

Contoh (ganti nilai dalam kurung sudut):

```bash
cd backend
PLACE_ID=1 node scripts/seed-owner.js          # reset klaim tempat uji
PLACE_ID=1 O_PASS=<password-owner> A_PASS=<password-admin> bash scripts/test-owner.sh
PLACE_ID=1 O_PASS=<password-owner> bash scripts/test-owner-edit.sh
PLACE_ID=1 LAT=-7.2756 LNG=112.7494 \
  S_EMAIL=mahasiswa.postman@example.com S_PASS=<password-mahasiswa> \
  A_EMAIL=<email-admin> A_PASS=<password-admin> \
  bash scripts/test-favorites.sh
```

Hasil lengkap dan uji perangkat nyata: `docs/test-plan.md`. Catatan uji lapangan di kafe: `docs/field-test.md`. Aturan skor: `docs/nugas-score.md`.

## Keterbatasan

- Mikrofon ponsel bukan alat ukur terkalibrasi. Nilai dB adalah **estimasi/indikator relatif** antar lokasi dan perangkat.
- Speed test memakai kuota hingga 80 MB per pengukuran, dipengaruhi kondisi jaringan, dan mengukur jalur HP ke server Cloudflare. Angkanya konsisten antar kafe tetapi lebih rendah dari Fast.com/Speedtest (mis. 31,6 vs 71 Mbps di Kedai Moncer), karena server dan jalur berbeda. Pengukuran memerlukan koneksi internet.
- Email pendaftar tidak diverifikasi (tanpa kode ke email dan tanpa lupa password), dan layar daftar masih menerima peran owner. Keduanya perlu dikerjakan sebelum rilis ke toko aplikasi, bersama hapus akun dari dalam aplikasi dan kebijakan privasi.
- Pengukuran dan koordinat dikirim oleh klien, sehingga pemalsuan data tidak sepenuhnya bisa dicegah (mitigasi di `docs/nugas-score.md`).
- CORS pada backend masih terbuka dan komunikasi aplikasi ke backend memakai HTTP selama pengembangan lokal. Untuk produksi, pasang HTTPS dan batasi `origin`.
- Android: izin internet, mikrofon, dan lokasi sudah dideklarasikan, tetapi pengujian perangkat nyata baru dilakukan di iPhone.
- Skor Nugas adalah alat bantu keputusan, bukan klaim ilmiah mutlak.

## Dokumentasi lain

- Daftar endpoint: [`docs/api-documentation.md`](docs/api-documentation.md)
- Aturan Skor Nugas: [`docs/nugas-score.md`](docs/nugas-score.md)
- Template uji lapangan: [`docs/field-test.md`](docs/field-test.md)
- Skema database: [`backend/db/schema.sql`](backend/db/schema.sql)
- ERD dan catatan pengukuran: `docs/erd.md`, `docs/measurement.md`
