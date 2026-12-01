# NugasSpot REST API

Base URL: `http://localhost:3000/api/v1`

Autentikasi memakai JWT: kirim header `Authorization: Bearer <token>`. Token didapat dari `POST /auth/login`. Setiap permintaan terlindungi memeriksa ulang akun di database: akun yang dinonaktifkan langsung ditolak (401) dan peran yang berlaku adalah peran terbaru di database.

## Format respons

Berhasil:

```json
{ "success": true, "message": "Data tempat", "data": { } }
```

Gagal:

```json
{ "success": false, "message": "Validasi gagal", "errors": { "field": ["pesan"] } }
```

| Kode | Arti |
|---|---|
| 200 / 201 | Berhasil / dibuat |
| 401 | Token tidak ada atau tidak valid |
| 403 | Peran tidak diizinkan |
| 404 | Data tidak ditemukan |
| 409 | Konflik (mis. klaim ganda, klaim sudah diproses) |
| 429 | Terlalu banyak percobaan (login gagal berulang atau pendaftaran massal dari satu IP) |
| 422 | Validasi gagal |
| 500 | Kesalahan server |

Peran: `student` (mahasiswa), `owner` (pemilik tempat), `admin`.

## Umum

| Metode | Path | Akses | Keterangan |
|---|---|---|---|
| GET | `/health` | publik | Status API |
| GET | `/health/db` | publik | Status koneksi database |

## Autentikasi

| Metode | Path | Akses | Keterangan |
|---|---|---|---|
| POST | `/auth/register` | publik | Registrasi akun. Dibatasi 20 per jam per IP (`REGISTER_LIMIT`) |
| POST | `/auth/login` | publik | Login, mengembalikan `data.token`. Dibatasi 10 percobaan gagal per 15 menit per IP (`LOGIN_FAIL_LIMIT`) |
| GET | `/auth/me` | login | Profil pengguna saat ini |

## Tempat

| Metode | Path | Akses | Keterangan |
|---|---|---|---|
| GET | `/places` | login | Daftar tempat dengan filter (lihat di bawah) |
| GET | `/places/:id` | login | Detail tempat |
| POST | `/places` | student, admin | Tambah tempat. Mahasiswa: status `pending`; admin: langsung `verified` |
| PATCH | `/places/:id` | admin | Ubah data tempat |
| PATCH | `/places/:id/verification` | admin | Body `{status: "verified" \| "rejected"}` |
| DELETE | `/places/:id` | admin | Hapus tempat |
| GET | `/places/:id/score` | login | Rincian Skor Nugas |

Parameter `GET /places`:

| Parameter | Keterangan |
|---|---|
| `q` | Cari nama atau alamat |
| `sort` | `name`, `score`, atau `distance` (butuh `lat` dan `lng`) |
| `min_score`, `max_score` | Rentang Skor Nugas |
| `lat`, `lng`, `radius_km` | Filter jarak. `radius_km` harus lebih dari 0 dan maksimal 100; `lat` dan `lng` wajib bila memakai `radius_km`. Tiap item memuat `distance_km` |
| `status` | `pending` (khusus admin) |
| `page`, `limit` | Paginasi (`limit` maks 50, default 20) |

Contoh: `GET /places?lat=-7.2756&lng=112.7494&radius_km=1&min_score=6&sort=distance`

## Pengukuran

| Metode | Path | Akses | Keterangan |
|---|---|---|---|
| POST | `/places/:id/measurements` | student | Kirim hasil pengukuran kebisingan/internet. Divalidasi GPS terhadap radius tempat |
| GET | `/places/:id/measurements` | login | Riwayat pengukuran tempat |
| GET | `/speedtest/ping` | login | Titik ukur latensi ke server NugasSpot. **Tidak dipakai aplikasi sejak v1.1** (lihat `docs/measurement.md`) |
| GET | `/speedtest/payload` | login | Muatan acak 100 KB sampai 5 MB. **Tidak dipakai aplikasi sejak v1.1** |

## Laporan fasilitas

| Metode | Path | Akses | Keterangan |
|---|---|---|---|
| POST | `/places/:id/reports` | student | Body `{type: "outlets" \| "crowd", value: 1-3, note?, latitude, longitude}`. Dibatasi 1 kali per 30 menit untuk pengguna, tempat, dan tipe yang sama. Di luar radius disimpan sebagai `out_of_radius` dan tidak memengaruhi skor |
| GET | `/places/:id/reports` | login | Laporan sebuah tempat |
| PATCH | `/reports/:id/moderation` | admin | Body `{status: "active" \| "removed"}`; skor dihitung ulang |

## Favorit (mahasiswa)

| Metode | Path | Keterangan |
|---|---|---|
| GET | `/favorites` | Daftar favorit milik sendiri |
| PUT | `/places/:id/favorite` | Tambah favorit (idempoten) |
| DELETE | `/places/:id/favorite` | Hapus favorit (idempoten) |

## Pemilik tempat

| Metode | Path | Keterangan |
|---|---|---|
| POST | `/places/:id/claims` | Ajukan klaim. Body `{evidence}` (10-1000 karakter). Hanya tempat `verified` yang belum dimiliki. Tidak boleh ada klaim `pending` ganda untuk tempat yang sama |
| GET | `/claims/mine` | Status klaim milik sendiri |
| GET | `/owner/dashboard` | Ringkasan per tempat milik sendiri: skor, jumlah pengukuran valid, laporan valid, favorit, beserta total |
| GET | `/owner/places/:id` | Info yang dapat diedit (hanya pemilik tempat) |
| PATCH | `/owner/places/:id` | Body `{description?, open_time?, close_time?}`; jam berformat `HH:MM`, `null` untuk mengosongkan. Nama, alamat, dan koordinat tidak dapat diubah pemilik |

## Admin

| Metode | Path | Keterangan |
|---|---|---|
| GET | `/admin/reports?status=active\|removed\|all&page&limit` | Daftar laporan untuk moderasi |
| GET | `/admin/claims?status=pending\|approved\|rejected\|all&page&limit` | Daftar klaim tempat |
| PATCH | `/admin/claims/:id` | Body `{decision: "approve" \| "reject", note?}`. Persetujuan mengisi `places.owner_id` dan otomatis menolak klaim `pending` lain untuk tempat yang sama (satu transaksi) |

Endpoint admin lain: `PATCH /places/:id`, `PATCH /places/:id/verification`, `DELETE /places/:id`, `PATCH /reports/:id/moderation` (lihat bagian masing-masing).

## Aturan bisnis ringkas

- Radius validasi GPS default 100 m per tempat; akurasi GPS maksimal 50 m.
- Skor Nugas = 0,35 ketenangan + 0,30 internet + 0,20 stopkontak + 0,15 keramaian; minimal 3 pengukuran valid.
- Hanya data berstatus `valid` dan `active` yang dihitung pada skor dan statistik owner.
