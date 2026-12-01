# Aturan Skor Nugas

Skor Nugas (0 sampai 10) adalah alat bantu memilih tempat belajar, bukan klaim ilmiah mutlak. Perhitungannya ada di `backend/services/nugasScore.js` (fungsi murni tanpa akses database) dan normalisasi pengukuran di `backend/services/measurementScore.js`. Semua nilai di bawah adalah rancangan awal yang boleh dikalibrasi ulang setelah uji lapangan.

## Rumus

```
Skor Nugas = 0,35 x Tenang + 0,30 x Internet + 0,20 x Stopkontak + 0,15 x Keramaian
```

Setiap komponen berskala 0 sampai 10 (makin tinggi makin nyaman).

## Komponen dari pengukuran (per pengukuran, saat dikirim)

| Komponen | Sumber | Normalisasi |
|---|---|---|
| Tenang | Estimasi dB dari mikrofon (rata-rata energi 10 detik) | 35 dB atau kurang = 10; 85 dB atau lebih = 0; linear |
| Internet | Download dan ping ke server speed test publik | 0,7 x skor download + 0,3 x skor ping. Download: 0 Mbps = 0, 25 Mbps atau lebih = 10. Ping: 30 ms atau kurang = 10, 300 ms atau lebih = 0 |

Nilai mentah (`noise_db`, `download_mbps`, `ping_ms`) disimpan terpisah dari nilai ternormalisasi, sehingga aturan bisa diubah tanpa kehilangan data. Pengukuran yang ditolak validasi GPS tidak mendapat skor.

## Komponen dari laporan pengguna

| Komponen | Pilihan laporan | Skor |
|---|---|---|
| Stopkontak | 1 tidak ada, 2 sedikit, 3 banyak | 0, 5, 10 |
| Keramaian | 1 sepi, 2 sedang, 3 ramai | 10, 6, 3 |

Hanya laporan dengan `validation_status = valid` (dalam radius tempat) dan `moderation_status = active` yang dihitung. Satu pengguna hanya dapat mengirim satu laporan per jenis per tempat setiap 30 menit.

## Agregasi

1. **Data yang dipakai**: pengukuran `valid`, `active`, dan bukan simulasi.
2. **Ambang minimum**: kurang dari 3 pengukuran valid berarti status `insufficient`. Aplikasi menampilkan "Data belum memadai", bukan angka.
3. **Bobot usia data**: 30 hari terakhir berbobot 1,0; 31 sampai 90 hari 0,5; lebih lama 0,25. Berlaku untuk pengukuran dan laporan.
4. **Outlier**: bila ada 5 sampel atau lebih, nilai dengan modified z-score (median dan MAD) di atas 3,5 dibuang. Dicek terpisah untuk kebisingan dan internet. Bila MAD = 0 (data seragam), tidak ada yang dibuang. Jumlah yang dibuang ditampilkan (`outliers_dropped`).
5. **Komponen kosong**: komponen yang belum punya data (misalnya belum ada laporan stopkontak) dikeluarkan, dan bobot sisanya dinormalisasi ke 1. Tujuannya agar skor tidak tertarik ke 0 hanya karena laporan belum ada. Bobot yang dipakai ditampilkan di rincian (`weights_used`).
6. **Pembulatan**: satu angka desimal.

## Contoh hitungan manual

Tenang 2,4; Internet 8,3; Stopkontak 5,0; Keramaian 3,0:

```
0,35 x 2,4 + 0,30 x 8,3 + 0,20 x 5,0 + 0,15 x 3,0
= 0,84 + 2,49 + 1,00 + 0,45 = 4,78  ->  4,8
```

Angka ini sama dengan yang tampil di aplikasi pada uji perangkat nyata (lihat `docs/test-plan.md`). Skenario lain (sampel kurang, data simulasi, bobot dinormalisasi, data lama, outlier) diuji di `backend/test/nugasScore.test.js`.

## Keterbatasan

- Mikrofon ponsel tidak terkalibrasi; nilai dB adalah indikator relatif antar lokasi dan perangkat.
- Skor dapat muncul dari kebisingan dan internet saja (tanpa laporan). Rincian komponen dan jumlah sampel selalu ditampilkan supaya pengguna tahu dasar skornya.
- Laporan stopkontak dan keramaian bersifat subjektif dan belum punya ambang minimum jumlah laporan.
- Batas warna kartu di aplikasi (hijau mulai 7, kuning mulai 4, di `_scoreColor`) masih asumsi dan perlu dicek terhadap sebaran skor dari data lapangan.
- Pengukuran dan koordinat dikirim oleh klien, sehingga pengguna yang sengaja memalsukan data tidak sepenuhnya bisa dicegah. Mitigasinya: validasi radius dan akurasi di server, deteksi lokasi palsu (Android), pembatasan laporan, bobot usia, pembuangan outlier, dan moderasi admin.
