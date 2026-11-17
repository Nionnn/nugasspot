# ERD NugasSpot v1

## Keputusan yang dikunci

| Topik | Keputusan |
|---|---|
| Role | Disimpan sebagai enum di `users.role`: student, owner, admin |
| Akun admin | Dibuat lewat seed/manual, tidak lewat pendaftaran publik |
| Pemilik tempat | Hanya mengklaim tempat yang sudah ada (`place_claims`), tidak membuat tempat |
| Tempat baru | Dibuat oleh mahasiswa atau admin; status awal `pending` sampai diverifikasi admin |
| Radius GPS | 100 meter (`places.validation_radius_m`), dihitung di backend dengan Haversine |
| Laporan | Langsung masuk skor jika GPS valid; admin dapat menandai `removed` |
| Status validasi | `validation_status` (GPS) dipisah dari `moderation_status` (admin) |
| Hapus data | Pengguna tidak dihapus permanen (`is_active`); data anak tempat ikut terhapus bila tempat dihapus |

## Diagram

```mermaid
erDiagram
  users ||--o{ places : "membuat (created_by)"
  users |o--o{ places : "memiliki (owner_id)"
  users ||--o{ measurements : "mengukur"
  places ||--o{ measurements : "memiliki"
  users ||--o{ reports : "melapor"
  places ||--o{ reports : "memiliki"
  users ||--o{ favorites : "menyimpan"
  places ||--o{ favorites : "disimpan"
  users ||--o{ place_claims : "mengajukan"
  places ||--o{ place_claims : "diklaim"
  places ||--o{ place_photos : "memiliki"
  users ||--o{ place_photos : "mengunggah"

  users {
    bigint id PK
    varchar name
    varchar email UK
    varchar password_hash
    enum role
    tinyint is_active
  }
  places {
    bigint id PK
    varchar name
    varchar address
    decimal latitude
    decimal longitude
    smallint validation_radius_m
    enum verification_status
    bigint created_by FK
    bigint owner_id FK
    decimal nugas_score
    int score_sample_count
  }
  measurements {
    bigint id PK
    bigint user_id FK
    bigint place_id FK
    decimal noise_db
    decimal download_mbps
    decimal ping_ms
    decimal distance_m
    enum validation_status
    enum moderation_status
    datetime measured_at
  }
  reports {
    bigint id PK
    bigint user_id FK
    bigint place_id FK
    enum type
    tinyint value
    decimal distance_m
    enum validation_status
    enum moderation_status
  }
  favorites {
    bigint user_id PK
    bigint place_id PK
  }
  place_claims {
    bigint id PK
    bigint place_id FK
    bigint owner_user_id FK
    enum status
    bigint reviewed_by FK
  }
  place_photos {
    bigint id PK
    bigint place_id FK
    bigint uploaded_by FK
    varchar file_path
  }
```

## Kode nilai laporan (`reports.value`)

| type | value |
|---|---|
| outlets (stopkontak) | 0 = tidak ada, 1 = sedikit, 2 = banyak |
| crowd (keramaian) | 1 = sepi, 2 = sedang, 3 = ramai |

## Aturan data yang masuk skor

Sebuah pengukuran atau laporan dihitung untuk Skor Nugas hanya jika
`validation_status = 'valid'` dan `moderation_status = 'active'`.

## Catatan desain

- `noise_db` adalah estimasi relatif dari mikrofon ponsel, bukan alat ukur terkalibrasi.
- Nilai mentah disimpan di tabel; normalisasi 0-10 dilakukan di service skor (backend).
- `places.nugas_score`, `score_sample_count`, dan `score_updated_at` adalah cache skor
  yang dihitung ulang saat ada data baru (tambahan di luar daftar tabel briefing awal).
- Aturan batas laporan per pengguna per tempat dijaga di backend (rate limit).
