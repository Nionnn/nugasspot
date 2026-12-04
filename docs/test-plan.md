# Rencana dan Hasil Pengujian NugasSpot

## 1. Ruang lingkup

Pengujian fungsional backend (REST API), hak akses per peran, validasi input dan skenario gagal, serta alur utama aplikasi mobile.

## 2. Lingkungan

| Komponen | Keterangan |
|---|---|
| Backend | Node.js + Express. Lokal: `http://localhost:3000/api/v1`. Online: `https://nugasspot-production.up.railway.app/api/v1` (Railway) |
| Database | MySQL lokal (pengembangan) dan MySQL di Railway (uji lapangan) |
| Mobile | Flutter di Chrome (pengembangan) dan iPhone (perangkat nyata; versi 1.2 memakai server online) |
| Alat | Tes unit (`npm test`), skrip `curl` di `backend/scripts`, koleksi Postman di `docs/postman` |

Akun uji dan cara menjalankan server ada di `README.md`. Akun di database lokal dan online berbeda.

## 3. Pengujian otomatis

Tes unit (`cd backend && npm test`, tanpa database): 15 tes, 15 lolos (dijalankan lagi setelah perbaikan `trust proxy`, 2 Des 2026). Mencakup perhitungan Skor Nugas (7 tes) serta middleware autentikasi dan pembatasan login (8 tes).

Skrip integrasi berikut membutuhkan server dan database hidup.

Jalankan saat server hidup. Contoh perintah ada di bagian "Pengujian" pada `README.md`.

| Skrip | Cakupan | Hasil | Tanggal |
|---|---|---|---|
| `test-reports.sh` | Laporan fasilitas, batas 30 menit, moderasi | 13/13 | |
| `test-favorites.sh` | Tambah, hapus, daftar favorit | 11/11 | |
| `test-admin.sh` | Daftar laporan admin | lolos | |
| `test-owner.sh` | Klaim tempat, persetujuan admin, dashboard owner | 15/15 | |
| `test-owner-edit.sh` | Edit info tempat oleh owner | 10/10 | |
| Postman: Owner, Claims & Filters | Klaim, verifikasi admin, owner, filter (25 request) | 29/29 tes lolos | 24 Nov 2026 |

Kolom tanggal diisi saat tes dijalankan ulang menjelang rilis.

## 4. Hak akses per peran

Isi kolom "Hasil" dengan kode HTTP yang benar-benar diterima (atau OK / GAGAL).

| Skenario | Peran | Diharapkan | Hasil |
|---|---|---|---|
| Akses endpoint tanpa token | tanpa login | 401 | |
| Token tidak valid | tanpa login | 401 | |
| Moderasi laporan (`PATCH /reports/:id/moderation`) | mahasiswa | 403 | |
| Ubah klaim (`PATCH /admin/claims/:id`) | mahasiswa / owner | 403 | |
| Ajukan klaim (`POST /places/:id/claims`) | mahasiswa | 403 | 403 ✔ |
| Lihat daftar klaim admin | owner | 403 | 403 ✔ |
| Edit info tempat (`PATCH /owner/places/:id`) | owner yang bukan pemilik tempat | 403 | |
| Edit info tempat | pemilik tempat | 200 | 200 ✔ |
| Edit info tempat | mahasiswa | 403 | 403 ✔ |
| Ubah nama/alamat/koordinat lewat endpoint owner | pemilik tempat | ditolak (422) atau diabaikan | 422 ✔ |
| Dashboard owner (`GET /owner/dashboard`) | mahasiswa | 403 | 403 ✔ |
| Hapus tempat (`DELETE /places/:id`) | mahasiswa | 403 | |

## 5. Validasi dan skenario gagal

| Skenario | Diharapkan |
|---|---|
| Registrasi dengan email yang sudah dipakai | 409 atau 422 |
| Login dengan password salah | 401 |
| Pengukuran di luar radius tempat | ditolak/dicatat tidak valid, tidak memengaruhi skor |
| Pengukuran dengan akurasi GPS lebih dari 50 m | ditolak/dicatat tidak valid |
| Laporan stopkontak/keramaian dua kali dalam 30 menit | ditolak pada kali kedua |
| Klaim dengan bukti kurang dari 10 karakter | 422 (terverifikasi) |
| Klaim pada tempat yang sudah dimiliki | 409 atau 422 |
| Klaim `pending` ganda untuk tempat yang sama | 409 (terverifikasi) |
| Keputusan pada klaim yang sudah diproses | 409 (terverifikasi) |
| `radius_km` di atas 100 atau tanpa `lat`/`lng` | 422 (terverifikasi) |
| Jam buka format salah (bukan `HH:MM`) | 422 (terverifikasi) |

## 6. Pengujian aplikasi mobile (manual)

Tandai ✔ bila lolos.

| Alur | Chrome | iPhone |
|---|---|---|
| Registrasi, login, logout | | login ✔ |
| Daftar tempat, pencarian, urut nama/skor | ✔ | ✔ |
| Filter lanjutan: rentang skor dan jarak, tombol Reset | ✔ | |
| Detail tempat dan rincian Skor Nugas | | ✔ |
| Pengukuran kebisingan dan internet, validasi lokasi | tidak berlaku | ✔ |
| Laporan stopkontak/keramaian | | ✔ |
| Favorit: tambah dan hapus | | ✔ |
| Owner: ajukan klaim, lihat "Klaim saya" | | |
| Owner: dashboard dan edit info tempat | | ✔ |
| Admin: moderasi laporan, verifikasi klaim | | ✔ (moderasi) |
| Daftar kosong, kehilangan koneksi, izin lokasi ditolak | ✔ (kosong, server mati) | |

Sensor mikrofon dan GPS yang sebenarnya hanya dapat diuji di perangkat nyata.

## 7. Hasil uji perangkat nyata

| Item | Nilai |
|---|---|
| Perangkat dan versi iOS | iPhone, iOS 27.3 (build rilis lewat `flutter run --release`) |
| Jaringan | Wi-Fi lokal yang sama dengan komputer pengembangan |
| Tanggal uji | 24-25 November 2026 |
| Temuan dan bug | Lihat daftar di bawah |
| Status perbaikan | Lihat daftar di bawah |

Hasil:

- Backend dapat dijangkau dari iPhone lewat IP jaringan lokal. Saat jaringan berganti, aplikasi perlu di-build ulang dengan `API_HOST` yang baru.
- GPS bekerja: koordinat dan akurasi (±6 sampai ±8 m) tampil di pratinjau pengukuran.
- Mikrofon bekerja: 20.0 dB di ruangan tenang dan 69.4 dB saat ada suara. Nilai ini estimasi relatif.
- Validasi lokasi: pengukuran dan laporan dari jarak 382 m ditolak dengan pesan yang jelas (batas 100 m). Pengukuran di dalam radius diterima dan tersimpan.
- Skor Nugas muncul setelah 4 pengukuran dan 2 laporan: 4.8 dari 10 (ketenangan 2.4, internet 8.3, stopkontak 5.0, keramaian 3.0). Hitungan manual dengan bobot 35/30/20/15 sama dengan yang tampil.
- Moderasi: skor tempat berubah setelah satu laporan dihapus oleh admin.
- Dashboard pemilik, edit info tempat, favorit, dan daftar tempat berfungsi.
- Temuan: jam buka tempat uji tampil "06:00 - 06:00". Penyebabnya data, bukan kode: parser impor OSM mengosongkan format yang tidak dikenal, jadi nilai itu diisi manual pada tempat uji. Di Kedai Moncer (buka 24 jam) nilai yang sama memang benar, tetapi tampilannya membingungkan. Sejak commit `71946c1`, jam buka yang sama dengan jam tutup tampil "Buka 24 jam".

## 8. Keterbatasan

- Nilai dB dari mikrofon ponsel adalah estimasi dan indikator relatif, bukan hasil alat terkalibrasi.
- Speed test dipengaruhi jaringan, server tujuan, dan perangkat, serta memakai kuota data.
- Pengujian bagian 3 sampai 7 dilakukan pada lingkungan lokal. Pengujian di server online (bagian 9) baru mencakup cek kesehatan, pendaftaran, dan pengukuran dari aplikasi; skrip integrasi belum dijalankan ulang terhadap server online.
- Uji perangkat nyata pada bagian 7 dilakukan sebelum v1.1. Saat itu speed test mengukur jalur HP ke laptop, sehingga angka internet pada hasil tersebut tidak mewakili internet tempat uji. Pengukuran ulang dicatat di `docs/field-test.md`.
- Speed test v1.2 membaca lebih rendah dari Fast.com dan Speedtest (bagian 9). Angkanya dipakai sebagai pembanding antar kafe, bukan nilai absolut.
- Verifikasi email belum ada, dan layar daftar masih menerima peran owner (lihat `README.md`).

## 9. Pengujian server online dan uji lapangan (Desember 2026)

Lingkungan: backend dan MySQL di Railway, aplikasi iPhone (v1.2) memakai `API_URL` online. Hasil yang sudah dikonfirmasi:

| Item | Hasil | Tanggal |
|---|---|---|
| Deployment Railway setelah perbaikan `trust proxy` (commit `fa4fc12`) | ACTIVE, log bersih (tanpa `ERR_ERL_UNEXPECTED_X_FORWARDED_FOR`) | 2 Des 2026 |
| `GET /api/v1/health` dari internet | `{"success":true,"message":"NugasSpot API berjalan"}` | 2 Des 2026 |
| Pendaftaran akun mahasiswa lewat aplikasi ke server online | berhasil | 2-3 Des 2026 |
| Pengukuran dari aplikasi ke server online, tempat Kedai Moncer | diterima dan menghasilkan skor | 2-3 Des 2026 |
| Tampilan jam buka 24 jam (commit `71946c1`) | tampil "Buka 24 jam" di HP | 4 Des 2026 |
| `flutter analyze` setelah speed test v1.2 | tanpa masalah | 4 Des 2026 |

Perbandingan speed test di Kedai Moncer (Wi-Fi tempat, jam berdekatan):

| Waktu | Alat | Download | Catatan |
|---|---|---|---|
| 2 Des, 23.49 | Speedtest (Ookla), multi koneksi | 258,85 Mbps | ping 6 ms idle |
| 2 Des, 23.50 | Fast.com | 190 Mbps | |
| 2 Des, 23.54 | Aplikasi v1.1 (1 koneksi, 5 MB) | 30,2 Mbps | ping 67 ms, 73,8 dB |
| 3 Des, 00.13 | Aplikasi v1.2 (4 koneksi paralel) | 31,6 Mbps | ping 68 ms, 71,0 dB |
| 3 Des, 00.14 | Fast.com | 71 Mbps | |

Temuan: empat koneksi paralel hampir tidak mengubah angka aplikasi (30,2 menjadi 31,6 Mbps), jadi penyebab selisih bukan fase awal TCP. Dugaan, belum dibuktikan: jalur HP ke server Cloudflare lebih lambat dibanding server Fast.com dan Speedtest di Surabaya (ping 67-68 ms dibanding 6 ms). Fast.com sendiri berubah dari 190 ke 71 Mbps dalam satu malam, sehingga pembanding pun hanya perkiraan. Dampak ke skor kecil karena nilai internet mencapai 10 pada 25 Mbps; skor Internet Kedai Moncer 9,3 (3 data) lalu 9,5 (6 pengukuran).

Skor Kedai Moncer di server online: 6,1 dari 10 (3 data pendukung: ketenangan 2,5, internet 9,3, stopkontak 10,0, keramaian 3,0). Kartu skor berikutnya: 6 pengukuran, 1 laporan stopkontak, 1 laporan keramaian, 2 nilai ekstrem diabaikan, internet 9,5, stopkontak 10,0, keramaian 3,0. Skor lama 7,2 berasal dari database lokal dan tidak ikut pindah, jadi tidak sebanding.

Belum diuji pada server online (isi saat dijalankan): alur lengkap moderasi tempat baru oleh admin dan hilangnya titik merah Moderasi, skrip `test-*.sh`, dan skenario hak akses bagian 4.

