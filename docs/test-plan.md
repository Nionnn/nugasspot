# Rencana dan Hasil Pengujian NugasSpot

## 1. Ruang lingkup

Pengujian fungsional backend (REST API), hak akses per peran, validasi input dan skenario gagal, serta alur utama aplikasi mobile.

## 2. Lingkungan

| Komponen | Keterangan |
|---|---|
| Backend | Node.js + Express, `http://localhost:3000/api/v1` |
| Database | MySQL lokal |
| Mobile | Flutter di Chrome (pengembangan) dan iPhone (perangkat nyata) |
| Alat | Skrip `curl` di `backend/scripts`, koleksi Postman di `docs/postman` |

Akun uji dan cara menjalankan server ada di `README.md`.

## 3. Pengujian otomatis (skrip)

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
| Registrasi, login, logout | | |
| Daftar tempat, pencarian, urut nama/skor | | |
| Filter lanjutan: rentang skor dan jarak, tombol Reset | | |
| Detail tempat dan rincian Skor Nugas | | |
| Pengukuran kebisingan dan internet, validasi lokasi | tidak berlaku | |
| Laporan stopkontak/keramaian | | |
| Favorit: tambah dan hapus | | |
| Owner: ajukan klaim, lihat "Klaim saya" | | |
| Owner: dashboard dan edit info tempat | | |
| Admin: moderasi laporan, verifikasi klaim | | |
| Daftar kosong, kehilangan koneksi, izin lokasi ditolak | | |

Sensor mikrofon dan GPS yang sebenarnya hanya dapat diuji di perangkat nyata.

## 7. Hasil uji perangkat nyata (isi sendiri)

| Item | Nilai |
|---|---|
| Perangkat dan versi iOS | |
| Jaringan | |
| Tanggal uji | |
| Temuan dan bug | |
| Status perbaikan | |

## 8. Keterbatasan

- Nilai dB dari mikrofon ponsel adalah estimasi dan indikator relatif, bukan hasil alat terkalibrasi.
- Speed test dipengaruhi jaringan, server tujuan, dan perangkat, serta memakai kuota data.
- Pengujian dilakukan pada lingkungan lokal, bukan server produksi.
