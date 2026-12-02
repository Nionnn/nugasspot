# Catatan Uji Lapangan (3 sampai 5 kafe)

Dokumen ini menjadi bahan bab pengujian artikel. Isi di lokasi, jangan dari ingatan.

## Prasyarat (sekali saja)

- Aplikasi v1.2 (speed test paralel ke server publik) terpasang di HP, backend dapat dijangkau dari HP.
- Pengukuran lama sudah dipensiunkan: `CONFIRM=yes node scripts/retire-old-measurements.js`.
- HP dan perangkat yang sama dipakai di semua lokasi. Catat modelnya di bawah.
- Siapkan pembanding: aplikasi speed test lain (mis. fast.com) dan aplikasi pengukur suara gratis. Pembanding dipakai untuk memeriksa kewajaran, bukan sebagai kebenaran mutlak.

Perangkat: ............................  Versi OS: ............  Jaringan: Wi-Fi tempat / seluler (coret salah satu)

## Prosedur per kafe

1. Pilih tempat di aplikasi, pastikan berada dalam radius dan GPS akurat (50 m atau lebih baik).
2. Lakukan minimal 3 pengukuran valid pada waktu berbeda (misalnya selang 10 sampai 15 menit). Saat 10 detik perekaman: jangan berbicara dan pegang HP di posisi yang sama.
3. Untuk tiap pengukuran, catat juga hasil pembanding (speed test lain dan pengukur suara).
4. Kirim laporan stopkontak dan keramaian sesuai kondisi sebenarnya.
5. Catat skor akhir tempat dan rinciannya setelah pengukuran ketiga.

## Data per kafe

Salin satu blok per kafe.

**Kafe**: ........................  **Tanggal**: ............  **Kondisi** (sepi/sedang/ramai): ............

| # | Jam | dB (app) | dB (pembanding) | Download Mbps (app) | Download Mbps (pembanding) | Ping ms | Jarak GPS (m) | Akurasi (m) | Status |
|---|---|---|---|---|---|---|---|---|---|
| 1 | | | | | | | | | |
| 2 | | | | | | | | | |
| 3 | | | | | | | | | |

Skor Nugas: ...... (Tenang ......, Internet ......, Stopkontak ......, Keramaian ......)  Jumlah sampel: ......

Kendala / kejadian aneh: ................................................................

## Rekap (isi setelah semua kafe)

| Kafe | Kondisi | Sampel valid | Rata-rata dB | Rata-rata Mbps | Skor Nugas | Warna kartu |
|---|---|---|---|---|---|---|
| | | | | | | |

## Pertanyaan yang harus terjawab dari data ini

- Apakah nilai dB aplikasi searah dengan pengukur pembanding (kafe yang lebih bising juga lebih tinggi)? Berapa selisih rata-ratanya?
- Apakah Mbps aplikasi mendekati speed test pembanding di tempat dan waktu yang sama?
- Apakah radius 100 m dan batas akurasi 50 m terlalu longgar atau terlalu ketat? Berapa pengukuran yang ditolak, dan karena apa?
- Apakah sebaran skor memakai rentang warna dengan baik? Bila hampir semua skor di bawah 4 atau di atas 7, batas `_scoreColor` perlu diubah.
- Apakah bobot 0,35/0,30/0,20/0,15 menghasilkan urutan tempat yang sesuai dengan kesan Anda di lokasi?
