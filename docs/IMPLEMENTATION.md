# Catatan implementasi ADR

Catatan keputusan awal bertanggal 15 Desember 2026 dipertahankan sebagai riwayat rancangan lokal. Pada 17 Desember 2026, ADR-014 menambahkan REST CRUD agenda dengan PHP/PDO dan MariaDB, serta memperbarui status ADR-003/013. XAMPP dipakai sebagai pilihan untuk menjalankan backend lokal. Belum ada login atau server hosting.

| ADR | Implementasi |
| --- | --- |
| 001 | Flutter Android, SDK lokal 3.47.7/Dart 3.13.5; platform lain menampilkan batasan dukungan |
| 002 | sqflite, skema versi 2: tabel lama dipertahankan, `activities.server_id` memetakan cache kegiatan API ke ID lokal |
| 003 | Diperbarui oleh ADR-014: API agenda PHP/PDO CRUD; GET AlAdhan tetap layanan jadwal salat yang terpisah |
| 004 | Adapter AlAdhan, validasi kalender penuh, cache dua bulan bila jendela melintasi bulan |
| 005 | Dio 5.11.1 terkunci di pubspec.lock, timeout, pesan error terpusat |
| 006 | GetX untuk state bersama dan navigasi; FutureBuilder untuk pemuatan jadwal |
| 007 | flutter_local_notifications 19.5.0, jadwal sekali per kejadian, UTC dan zona IANA |
| 008 | WorkManager 0.10.10 unik setiap 12 jam, constraint jaringan; callback release top-level |
| 009 | ID job persisten, rekonsiliasi idempoten, catatan error, lease SQL lintas isolate |
| 010 | ML Kit Latin, kamera/galeri, hasil teks dipilih/dikoreksi, konfirmasi tanggal sebelum simpan |
| 011 | Waktu kejadian UTC; wilayah/kegiatan menyimpan zona IANA; pusat kota tanpa GPS |
| 012 | Tanpa login, tanpa secret/API key; tema SharedPreferences; pengaturan operasional SQLite |
| 013 | Batasan tanpa autentikasi dipertahankan; penggunaan backend saat ini hanya untuk demo lokal sesuai ADR-014 |
| 015 | Kanal suara terpisah untuk adzan Subuh/salat lain, demo notifikasi terjadwal, jeda pengingat salat yang dapat dipilih, pengulangan agenda maksimal lima kali; rincian di ADR-015 |
| 016 | Layar awal ditampilkan sebelum sinkronisasi server, rekonsiliasi notifikasi, dan pendaftaran WorkManager selesai; rincian di ADR-016 |

Backend dapat ditemukan di `backend/`. Skema impor ada di `backend/database.sql`; klien Dio ada di `lib/features/agenda/activity_api.dart`; instruksi IP XAMPP, emulator, dan HP fisik ada di `docs/API.md`.

Suara adzan dan pengulangan pengingat dicatat di [ADR-015](ADR-015-suara-pengingat-dan-ulangan.md). Audio Android ada di `android/app/src/main/res/raw/`; pratinjau dan pengaturan suara ada di `lib/features/settings/settings_page.dart`; kanal notifikasi ada di `lib/core/notifications/notification_service.dart`; jadwal pengulangan serta pembatalannya ada di `lib/core/notifications/reminder_scheduler.dart`. TTS judul kegiatan tidak disertakan.

## Penyesuaian skema dari rancangan awal

Cache SQLite menyimpan ID baris lokal dan `server_id` secara terpisah. Kegiatan server dan kegiatan HP dapat hidup berdampingan tanpa menimpa ID atau data lama. Pengingat kegiatan berada pada baris kegiatan, pengingat salat pada settings, sedangkan pekerjaan OS berada pada notification_jobs. Tidak ada unggah otomatis untuk kegiatan lokal/offline.

Notifikasi dijadwalkan dalam UTC menggunakan timezone; tidak perlu membaca zona perangkat karena waktu kejadian ditentukan oleh wilayah atau zona kegiatan yang dipilih. Perubahan konfigurasi dan resume aplikasi memicu rekonsiliasi. Receiver plugin menangani reboot dan pembaruan aplikasi; perubahan jam/zona ketika aplikasi tidak dibuka belum diuji pada perangkat.

Lease penjadwalan berlaku 5 menit untuk satu batch lokal. Jika proses mati, lease kedaluwarsa dan batch berikut dapat memulihkan niat yang belum diterapkan. Transaksi SQL tidak dianggap sama dengan transaksi OS.

Jendela pengingat 7 hari perlu diperpanjang saat aplikasi dibuka atau background task berjalan. Pengingat yang lebih jauh disimpan sebagai aturan kegiatan, bukan langsung dijadwalkan. Jika Android terus menunda background task dan aplikasi lama tidak dibuka, jendela dapat habis.

## Bukti sumber dan pengujian

Respons asli AlAdhan diambil melalui HTTPS pada 15 Desember 2026 untuk kalender Desember 2026, koordinat -3.3186,114.5944, method=20. Fixture disimpan pada test/fixtures/aladhan-banjarmasin-2026-12.json, bukan data produksi yang disuntikkan ke aplikasi. Zona yang dikembalikan adalah Asia/Makassar, dan string waktu memuat suffix WITA.

Screenshot pada test/goldens adalah hasil render widget Flutter. Untuk kestabilan screenshot, clock pengujian dibekukan pada 15 Desember 2026 09.00 WITA. Tidak ada kegiatan contoh yang dimasukkan ke database produksi.

Pengujian otomatis mencakup parsing, data cacat, HTTP 429, offset lintas hari, data kota lain, agenda selesai, CRUD SQLite, penggantian/pembatalan job, idempotensi, izin ditolak, kegagalan platform dan pemulihan, lease, cache, navigasi, empty state, mode gelap, dan form edit.

Tidak ada HP Android atau AVD yang terhubung pada saat pemeriksaan. OCR native, penyampaian notifikasi aktual, reboot, force-stop, dan perilaku penghemat baterai harus diuji pada HP. Build APK membuktikan kompilasi dan pengemasan, bukan bahwa semua perilaku OS telah lulus uji.

## Referensi desain

[Pillars](https://thepillarsapp.com/) dipakai sebagai referensi hierarki informasi dan antarmuka yang tenang. Tampilan, kode, warna, ornamen lengkung, dan navigasi aplikasi ini dibuat sendiri. Tidak menyalin screenshot atau aset merek Pillars ke produk.

Palet: hijau #174E42, krem #F7F5EE, permukaan #FFFEFA. Roboto dibundel dari distribusi Flutter, dengan lisensinya di assets/fonts/LICENSE.txt. Tidak memuat font dari internet.

## Hal yang belum menjadi fitur

Autentikasi/pengelolaan akun pengurus, sinkronisasi otomatis untuk kegiatan yang dibuat saat offline, GPS otomatis, kalender Hijriah, arah kiblat, audio azan panjang, backup/restore, dan kegiatan berulang belum menjadi fitur.

## Kompatibilitas build yang diverifikasi

WorkManager awal 0.9.0+3 menarik implementasi Android yang tidak mengompilasi kelas plugin pada kombinasi AGP 9 dan android.builtInKotlin=false. Diganti ke 0.10.10 setelah memeriksa changelog maintainer; perbaikan terkait tercatat mulai 0.10.6. [Changelog WorkManager](https://pub.dev/packages/workmanager/changelog).

Kompilasi inkremental Kotlin dimatikan karena sumber Pub berada di C: dan proyek di D:, yang menyebabkan kegagalan cache. Skrip tool/build-android.ps1 mengatur direktori socket sementara Java di dalam proyek untuk menghindari kegagalan loopback dari direktori temp Windows yang panjang. Tidak mengedit kode SDK atau sumber paket di cache global.
