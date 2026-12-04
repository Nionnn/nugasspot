# Catatan Uji Lapangan (3 sampai 5 kafe)

Dokumen ini menjadi bahan bab pengujian artikel. Isi di lokasi, jangan dari ingatan.

## Prasyarat (sekali saja)

- Aplikasi v1.2 (speed test paralel ke server publik) terpasang di HP, backend dapat dijangkau dari HP.
- Pengukuran v1.1 (satu koneksi) tidak dipensiunkan: hasilnya hampir sama dengan v1.2 (30,2 vs 31,6 Mbps di Kedai Moncer), jadi tetap dihitung. Sebutkan di laporan bahwa sebagian data awal memakai v1.1.
- HP dan perangkat yang sama dipakai di semua lokasi. Catat modelnya di bawah.
- Siapkan pembanding: aplikasi speed test lain (mis. fast.com) dan aplikasi pengukur suara gratis. Pembanding dipakai untuk memeriksa kewajaran, bukan sebagai kebenaran mutlak.

Perangkat: iPhone  Versi OS: iOS 27.3  Jaringan: Wi-Fi tempat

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

## Data terisi

**Kafe**: Kedai Moncer (buka 24 jam, Jl. Ngagel No.145, Surabaya)  **Tanggal**: 2-3 Desember 2026 (malam)  **Kondisi**: belum dicatat

| # | Jam | dB (app) | dB (pembanding) | Download Mbps (app) | Download Mbps (pembanding) | Ping ms | Jarak GPS (m) | Akurasi (m) | Status |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 23.54 | 73,8 | - | 30,2 (v1.1) | 190 (Fast.com 23.50), 258,85 (Speedtest 23.49) | 67 | - | ±0 | valid |
| 2 | 00.13 | 71,0 | - | 31,6 (v1.2) | 71 (Fast.com 00.14) | 68 | - | ±11 | dikirim |

Catatan: basis data mencatat 6 pengukuran untuk tempat ini (4 lainnya belum tercatat rinci di sini). Lengkapi dari riwayat aplikasi bila diperlukan.

Skor Nugas: 6,1 pada 3 data pendukung (Tenang 2,5, Internet 9,3, Stopkontak 10,0, Keramaian 3,0). Kartu berikutnya: 6 pengukuran, Internet 9,5, Stopkontak 10,0, Keramaian 3,0, 2 nilai ekstrem diabaikan.

Kendala / kejadian aneh: Fast.com berubah dari 190 ke 71 Mbps dalam satu malam, sedangkan aplikasi stabil di 30-32 Mbps. Jam buka "06:00 - 06:00" ternyata benar (24 jam), tampilan diperbaiki menjadi "Buka 24 jam". dB pembanding (pengukur suara lain) belum diisi.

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
