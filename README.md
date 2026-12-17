# Pengingat Jadwal Ibadah dan Kegiatan Masjid

Aplikasi Flutter Android dengan nama tampilan **Ruang Ibadah**. Jadwal salat diambil dari AlAdhan. Agenda memakai REST API PHP/MariaDB saat tersambung dan di-cache di SQLite HP untuk pengingat lokal.

## Fitur yang diimplementasikan

- Pilihan pusat kota Banjarmasin, Jakarta, Bandung, Surabaya, dan Makassar.
- Jadwal lima waktu berdasarkan tanggal dan zona wilayah; cache bulanan; penanganan koneksi, timeout, HTTP, JSON, dan data kosong.
- CRUD kegiatan masjid/ibadah pribadi, kategori, filter tanggal, status selesai, dan pengingat.
- REST API PHP/PDO untuk CRUD agenda; skema MariaDB dan langkah XAMPP ada di [docs/API.md](docs/API.md).
- Notifikasi lokal dengan kanal adzan Subuh/salat lain, pratinjau audio dan notifikasi, percobaan kanal alarm bawaan HP jika penjadwalan kanal adzan mengembalikan error, serta status izin Android.
- Pengaturan waktu bunyi salat: tepat saat waktu salat atau 1, 5, 10, 15, dan 30 menit sebelumnya. Demo dapat menjadwalkan notifikasi nyata sekitar satu menit ke depan dengan suara yang dipilih.
- Pengulangan pengingat kegiatan tiap 1 atau 5 menit (maksimal lima pengulangan); membuka notifikasi menghentikan pengulangan tersisa.
- WorkManager untuk pembaruan yang boleh ditunda, dicoba setiap 12 jam.
- ML Kit Text Recognition Latin dari kamera/galeri; pengguna memilih teks dan mengonfirmasi tanggal/jam.
- Mode terang/gelap; font dibundel offline; UI berbahasa Indonesia.

**Belum termasuk:** login pengurus, autentikasi API, sinkronisasi otomatis untuk kegiatan lokal/offline, GPS otomatis, kegiatan berulang di kalender, arah kiblat, kalender Hijriah, backup, dan layanan alarm audio yang terus memutar adzan setelah notifikasi muncul. Pratinjau audio di Pengaturan dapat memutar rekaman penuh saat aplikasi terbuka. GET API AlAdhan dan CRUD REST agenda adalah dua layanan berbeda.

### Menjalankan versi web

Web memakai SQLite yang tersimpan di IndexedDB browser. Siapkan aset SQLite sekali dari folder ini, lalu jalankan atau build dengan entrypoint web:

```powershell
& 'D:\flutter\bin\dart.bat' run sqflite_common_ffi_web:setup
& 'D:\flutter\bin\flutter.bat' run -d chrome -t lib/main_web.dart --web-port 7357
& 'D:\flutter\bin\flutter.bat' build web -t lib/main_web.dart --no-web-resources-cdn
```

Deploy isi `build/web` ke hosting statis. Browser harus mengizinkan IndexedDB dan mengunduh aset web SQLite (`sqlite3.wasm` dan `sqflite_sw.js`). Data agenda tetap berada di browser yang digunakan dan tidak tersinkron ke perangkat lain. Pengingat notifikasi, pembaruan latar belakang, dan pemindaian OCR poster hanya tersedia pada aplikasi Android.

File percobaan web_entrypoint.dart dipindahkan ke **lib/main_web.dart** agar memiliki URI package dan menghindari benturan dengan bootstrap internal Flutter bernama web_entrypoint.dart. Pilih konfigurasi **Chrome · Web entry point** di VS Code jika membuka folder pengingatsolat, atau **Ruang Ibadah · Chrome** jika membuka folder induk. Entry point Android tetap lib/main.dart. Gunakan host dan port yang sama karena penyimpanan IndexedDB mengikuti origin browser.

### Menyiapkan backend REST agenda

Ikuti langkah XAMPP, impor database, dan pengaturan alamat emulator/HP di [docs/API.md](docs/API.md). Kegiatan dari server di-cache di SQLite untuk pengingat. Kegiatan lama/lokal tidak diunggah otomatis. Tanpa backend, aplikasi tetap bisa menyimpan kegiatan lokal dan memberi tahu status sambungan di halaman Agenda.

## Menjalankan

Dari folder ini dengan HP/emulator Android aktif:

```powershell
& 'D:\flutter\bin\flutter.bat' pub get
& 'D:\flutter\bin\flutter.bat' run -d <device-id>
```

SDK yang digunakan: Flutter 3.47.7, Dart 3.13.5, Java 17. Minimum Android pada SDK ini adalah API 24 (Android 7). pubspec.lock menyimpan dependency hasil resolusi. Android tetap menjadi target utama; web mendukung jadwal dan agenda dengan penyimpanan lokal browser, tanpa fitur platform native Android.

Jika Gradle Windows mengeluh tidak dapat membuat koneksi loopback, gunakan skrip yang menyiapkan direktori temporary socket lebih pendek:

```powershell
.\tool\build-android.ps1 -Mode debug
# Jika SDK belum tertulis di android/local.properties:
.\tool\build-android.ps1 -Mode debug -FlutterSdk 'D:\flutter'
```

Hasil build debug: build/app/outputs/flutter-apk/app-debug.apk. APK debug untuk pengujian lokal, bukan paket rilis Play Store. Konfigurasi signing release bawaan template masih memakai debug key; siapkan signing milik Anda sebelum distribusi produksi.

## Pemeriksaan kode dan test

```powershell
& 'D:\flutter\bin\flutter.bat' analyze
& 'D:\flutter\bin\flutter.bat' test
```

Pengujian menggunakan SQLite FFI in-memory dan respons AlAdhan asli yang direkam pada 15 Desember 2026. Platform notifikasi diganti fake hanya dalam test. Screenshot golden memakai waktu tetap 15 Desember 2026 09.00 WITA. Aplikasi produksi tidak menampilkan fixture atau kegiatan palsu.

Untuk memperbarui screenshot setelah perubahan UI yang disengaja:

```powershell
& 'D:\flutter\bin\flutter.bat' test --update-goldens
```

## Struktur

- lib/app: tema, state bersama, navigasi, onboarding.
- lib/features/prayer: model, adapter API, repository cache, layar salat/beranda.
- lib/features/agenda: model agenda, form/OCR, daftar dan detail.
- lib/features/settings: preferensi dan status pengingat.
- lib/core/database: skema, transaksi, lease penjadwalan.
- lib/core/notifications: plugin, rencana pengingat, rekonsiliasi OS.
- lib/core/background: callback dan pendaftaran WorkManager.
- lib/core/time: clock yang dapat dibekukan khusus pengujian.
- test: parsing, SQLite, penjadwalan, UI, dan form edit.

## Pengujian perangkat yang masih diperlukan

Tidak ada perangkat Android atau AVD saat implementasi. Verifikasi berikut di HP:

1. Buat pengingat dua menit ke depan; periksa saat layar terkunci.
2. Edit waktu lalu hapus kegiatan; pastikan pengingat lama tidak muncul.
3. Tolak/berikan izin notifikasi dan exact alarm; periksa status dan fallback.
4. Putar tiga demo suara, lalu uji notifikasi dengan suara pilihan; periksa kategori kanal di Pengaturan Android.
5. Atur pengulangan kegiatan 1 menit; pastikan notifikasi kedua dan seterusnya batal setelah notifikasi pertama dibuka.
6. Uji demo notifikasi terjadwal satu menit dan periksa suara yang dipilih.
7. Reboot, buka kembali, dan periksa job tersimpan.
8. Bedakan swipe recent apps dengan force-stop dari Settings.
9. Uji OCR poster Latin yang jelas dan buram, kamera, serta galeri.
10. Uji offline dengan cache yang ada dan cache yang habis.
11. Periksa perilaku penghemat baterai masing-masing merek HP.

Notifikasi yang terdaftar bukan bukti sudah diterima/dibaca. Jadwal salat dapat berbeda dari acuan masjid setempat. WorkManager tidak menjamin pekerjaan berjalan tepat setiap 12 jam.

## Dokumen dan referensi

[Panduan alur kode dan arsitektur](docs/PANDUAN-ALUR-KODE-DAN-ARSITEKTUR.md) menjelaskan workflow, lokasi implementasi, serta langkah aman untuk mengganti tema/ikon dan memigrasikan database.

[Workflow](../docs/workflow-aplikasi.html), [ADR awal](../docs/adr-arsitektur.html), [ADR backend REST 014](docs/ADR-014-rest-api-agenda.md), [ADR notifikasi/audio 015](docs/ADR-015-suara-pengingat-dan-ulangan.md), [panduan API/XAMPP](docs/API.md), [pratinjau desain](../docs/ui-preview.html), dan [catatan implementasi ADR](docs/IMPLEMENTATION.md).

Referensi desain: [Pillars](https://thepillarsapp.com/). UI dibuat sendiri dengan hijau #174E42 dan krem #F7F5EE; tanpa aset merek Pillars.

Referensi teknis: [AlAdhan](https://aladhan.com/prayer-times-api), [SQLite Flutter](https://docs.flutter.dev/cookbook/persistence/sqlite), [notifikasi 19.5.0](https://pub.dev/packages/flutter_local_notifications/versions/19.5.0), [changelog WorkManager](https://pub.dev/packages/workmanager/changelog), [ML Kit Flutter 0.15.0](https://pub.dev/packages/google_mlkit_text_recognition/versions/0.15.0). Lisensi Roboto ada di assets/fonts/LICENSE.txt.
