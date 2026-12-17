# Hasil validasi

Tanggal pemeriksaan: 17 Desember 2026. Hasil 15 Desember adalah pemeriksaan sebelum perubahan backend ini.

| Pemeriksaan | Hasil |
| --- | --- |
| Flutter SDK | 3.47.7 stable, Dart 3.13.5 |
| flutter analyze | Lulus, No issues found |
| flutter test | Lulus, 16 pengujian |
| API AlAdhan langsung | HTTP 200, kalender Desember 2026, zona Asia/Makassar |
| Parsing fixture asli | 31 tanggal dan lima waktu per tanggal |
| Galeri UI | Enam gambar berhasil dimuat; tidak ada overflow halaman pada lebar 1440 dan 390 |
| Screenshot Flutter | Ditinjau: onboarding, beranda, jadwal, agenda, pengaturan mode gelap, form |
| Build Android debug | Berhasil, build/app/outputs/flutter-apk/app-debug.apk |
| HP/emulator | Tidak tersedia saat pengerjaan |
| PHP 8.2 syntax lint | Lulus untuk `backend/index.php` dan `backend/config.php.example` |
| MariaDB/phpMyAdmin lokal | Database `pengingat_ibadah` dan tabel `activities` dibuat; `DESCRIBE activities` mengonfirmasi struktur kolom, 0 data contoh |
| REST CRUD end-to-end | Lulus di XAMPP lokal: `POST`, `GET`, `PUT`, dan `DELETE`; baris uji sudah dihapus dan `GET` daftar kembali `{"data":[]}` |
| Flutter analyze/test/build setelah perubahan REST | Belum dijalankan; Dart CLI dari lingkungan pemeriksaan gagal saat membaca `Platform.resolvedExecutable`, jadi perubahan Flutter belum diklaim lulus kompilasi |

Perubahan terakhir pada resource ikon dikemas ulang dalam APK final. Tidak ada klaim bahwa OCR native atau notifikasi OS telah lulus uji perangkat. Daftar pengujian HP ada pada README.

APK debug dari 15 Desember adalah hasil sebelum perubahan REST dan belum membuktikan kompilasi versi terbaru. Signing distribusi produksi belum disiapkan. Tangkapan layar salat memakai respons asli yang direkam dan clock tetap, bukan data yang ditanam di aplikasi produksi. Berkas backend saat ini disalin ke `C:\xampp\htdocs\pengingat-api`; langkah koneksi emulator/HP ada di [API.md](API.md).

## Perubahan audio/pengingat 17 Desember 2026

| Pemeriksaan | Hasil |
| --- | --- |
| Dua rekaman masukan | Disalin ke Android `res/raw` sebagai `adhan_fajr.mp3` (11.744.593 byte) dan `adhan_other.mp3` (563.672 byte); header yang diperiksa adalah ID3 pada berkas Fajr dan frame MPEG pada berkas Assem |
| `flutter analyze` setelah perubahan | Lulus: `No issues found!` |
| Tes terfokus planner salat/agenda dan database scheduler | Lulus: 16 tes, termasuk enam pengingat agenda serta pembatalan sisanya setelah notifikasi dibuka |
| Seluruh `flutter test` | Belum lulus: 4 kegagalan widget/golden yang tidak menyentuh test planner. `app_test.dart` menemukan tampilan awal berbeda dari teks yang diharapkan; golden `onboarding.png`, `activity-form.png`, dan `home-schedule.png` berbeda dari hasil render saat ini. Goldens tidak diperbarui otomatis |
| Build Android debug setelah perubahan | Lulus: `build/app/outputs/flutter-apk/app-debug.apk` |
| Resource audio dalam APK | `aapt dump resources` menemukan `raw/adhan_fajr` dan `raw/adhan_other` |
| Perangkat Flutter | HP SM G985F / Android 13 terdeteksi oleh `flutter devices` |
| Playback audio dan suara notifikasi | Belum diuji pada perangkat. Pengujian manual di HP diperlukan untuk memeriksa kanal, volume, mode Jangan Ganggu, audio fallback, dan demo terjadwal |
| Uji instalasi di perangkat fisik | Belum dilakukan; build APK tidak membuktikan suara notifikasi benar-benar terdengar di HP |

Pembaruan kode Pengaturan, demo satu menit, penghapusan TTS, dan startup responsif tanggal 17 Desember belum dapat divalidasi ulang di lingkungan ini: Flutter/Dart CLI berhenti sebelum analisis/build dengan kegagalan lingkungan (`Platform.resolvedExecutable` bernilai null atau proses CLI tidak mengeluarkan hasil). Build APK yang sudah ada tidak memuat pembaruan tersebut. Lihat [ADR-015](ADR-015-suara-pengingat-dan-ulangan.md) dan [ADR-016](ADR-016-startup-responsif.md).
