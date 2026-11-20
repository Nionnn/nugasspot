# API Places (Minggu 2, v0.2-places)

Base URL lokal: `http://localhost:3000/api/v1`

Semua endpoint tempat memerlukan header `Authorization: Bearer <token>`.
Tanpa token, server menjawab **401**.

## Endpoint

| Method | Path | Role | Keterangan | Respons |
|---|---|---|---|---|
| GET | `/places` | Mahasiswa, Admin | Daftar tempat (`items` berupa array) | 200 |
| GET | `/places?q=kata` | Mahasiswa, Admin | Pencarian berdasarkan kata kunci | 200 |
| GET | `/places?min_score=6` | Mahasiswa, Admin | Filter skor minimum | 200 |
| GET | `/places?lat=..&lng=..&radius_km=5&sort=distance` | Mahasiswa, Admin | Filter radius, hasil memuat `distance_km` dan diurutkan jarak | 200 |
| GET | `/places?radius_km=5` | Mahasiswa, Admin | Radius tanpa `lat`/`lng` ditolak | 422 |
| GET | `/places?status=pending` | Admin | Melihat tempat yang menunggu verifikasi | 200 |
| GET | `/places/:id` | Mahasiswa, Admin | Detail tempat | 200 / 404 jika tidak ada |
| POST | `/places` | Mahasiswa | Tambah tempat, status awal `pending` | 201 / 422 jika data tidak valid |
| PATCH | `/places/:id` | Admin | Ubah data tempat | 200 (mahasiswa: 403) |
| PATCH | `/places/:id/verification` | Admin | Verifikasi tempat | 200 (mahasiswa: 403) |
| DELETE | `/places/:id` | Admin | Hapus tempat | 200 |

## Alur persetujuan

1. Mahasiswa menambah tempat, statusnya `pending` (201).
2. Admin melihat daftar `status=pending`.
3. Admin memverifikasi lewat `PATCH /places/:id/verification`.
4. Admin dapat mengubah atau menghapus tempat. Setelah dihapus, `GET /places/:id` menjawab 404.

## Hasil pengujian Postman

Koleksi: `docs/postman/nugasspot_places.postman_collection.json`
Hasil Run: **22 tes lulus, 0 gagal, 0 error** (19 request, 1 iterasi).

Skenario yang diuji:
- Berhasil: daftar, cari, filter skor, radius, detail, tambah, verifikasi, ubah, hapus.
- Validasi: radius tanpa lat/lng (422), tambah tempat tidak valid (422).
- Otorisasi: mahasiswa mengubah atau memverifikasi (403), tanpa token (401).
- Tidak ditemukan: tempat tidak ada dan tempat yang sudah dihapus (404).

## Menjalankan ulang uji

1. Jalankan backend: `cd backend && node index.js`.
2. Impor koleksi Places ke Postman.
3. Isi variabel koleksi (`adminEmail`, `adminPassword`, `studentEmail`, `studentPassword`). Jangan commit nilai password.
4. Jalankan **Run collection**.
