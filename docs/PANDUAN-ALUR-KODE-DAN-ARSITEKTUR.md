# Panduan Memahami Alur Kode dan Arsitektur Ruang Ibadah

Panduan ini menunjukkan alur aplikasi dan lokasi kode yang relevan untuk presentasi maupun perubahan fitur. Nomor baris adalah titik awal untuk mencari bagian tersebut; setelah perubahan kode, nomor baris dapat bergeser.

## Ringkasan arsitektur

Aplikasi menggunakan struktur **feature-first dengan beberapa lapisan**: layar berada di `features/`, keadaan dan alur aplikasi dikoordinasikan oleh controller GetX, sedangkan akses API, SQLite, notifikasi, dan pekerjaan latar ditempatkan di kelas layanan/repository terpisah.

```text
UI Flutter (View)
  ├─ GetBuilder + setState
  └─ AppController (pengatur state dan alur aplikasi)
       ├─ PrayerRepository → PrayerApi/Dio → AlAdhan
       │                    └→ AppDatabase/SQLite (cache jadwal)
       ├─ DioActivityApi → PHP/PDO REST API → MariaDB/MySQL
       │                    └→ AppDatabase/SQLite (cache agenda)
       └─ ReminderScheduler → NotificationService → notifikasi Android

Activity, PrayerDay, AppSettings = model/data aplikasi
ActivityForm → ImagePicker → ML Kit Text Recognition → teks untuk diperiksa pengguna
```

### Apakah ini MVC?

Strukturnya **mirip MVC, tetapi bukan MVC klasik yang diterapkan secara ketat**:

- **View:** widget dan halaman seperti `HomePage`, `PrayerPage`, `AgendaPage`, `SettingsPage`, dan `ActivityForm`.
- **Controller:** `AppController` menyimpan state aplikasi dan mengoordinasikan operasi yang diminta UI. Kelas ini memakai `GetxController`.
- **Model:** `Activity`, `PrayerDay`, `PrayerTime`, `City`, dan `AppSettings` mewakili data aplikasi.
- **Lapisan data/integrasi:** `AppDatabase`, `PrayerRepository`, `PrayerApi`, `DioActivityApi`, `NotificationService`, dan `ReminderScheduler` menangani SQLite, jaringan, dan sistem Android.

Jadi, jawaban presentasi yang akurat: **“Aplikasi memakai arsitektur feature-first berlapis dengan controller GetX. Polanya memiliki unsur MVC, tetapi tidak mengklaim sebagai MVC klasik atau Clean Architecture penuh.”** BLoC dan Riverpod tidak digunakan. `setState` dipakai untuk state yang hanya diperlukan dalam widget/halaman tertentu.

## Peta folder utama

| Lokasi | Isi dan peran |
| --- | --- |
| `lib/main.dart` | Entry point Android, inisialisasi dasar, dan komposisi dependency aplikasi. |
| `lib/app/` | Controller, tema, shell navigasi, onboarding, dan widget tingkat aplikasi. |
| `lib/features/prayer/` | Beranda, halaman salat, model waktu, API AlAdhan, dan cache jadwal. |
| `lib/features/agenda/` | Model kegiatan, klien REST agenda, daftar/formulir agenda, OCR. |
| `lib/features/settings/` | Preferensi dan pengaturan pengingat. |
| `lib/core/database/` | Skema, migrasi, dan operasi SQLite. |
| `lib/core/notifications/` | Kanal notifikasi, perencanaan, penjadwalan, dan demo suara. |
| `lib/core/background/` | Callback dan pendaftaran WorkManager. |
| `backend/` | API PHP, konfigurasi contoh, dan skema MariaDB/MySQL. |
| `test/` | Test model, database, penjadwalan, form, dan tampilan. |
| `docs/` | ADR, panduan API/XAMPP, test case, dan panduan presentasi. |

## Alur aplikasi dari dibuka sampai dipakai

1. `main()` menyiapkan Flutter, format tanggal Indonesia, dan zona waktu. Pada Android, `bootstrap()` membuka SQLite, menginisialisasi notifikasi, membuat repository/controller/klien API, memuat data lokal, lalu menampilkan `IbadahApp`.
2. Pekerjaan yang dapat menunggu jaringan—sinkronisasi agenda, pembaruan jadwal salat, dan pendaftaran WorkManager—dijalankan setelah frame awal agar layar tidak menunggu server.
3. `IbadahApp` memakai `GetBuilder<AppController>` untuk memilih onboarding, pengaturan izin awal, atau shell navigasi.
4. Controller menerima aksi dari layar, meminta data ke repository/klien yang tepat, menyimpan hasil lokal bila diperlukan, lalu memanggil `update()` agar GetBuilder membangun ulang tampilan.

Lokasi: [main.dart:19](../lib/main.dart#L19), [main.dart:46](../lib/main.dart#L46), [app.dart:70](../lib/app/app.dart#L70), [app_controller.dart:51](../lib/app/app_controller.dart#L51), [app_controller.dart:71](../lib/app/app_controller.dart#L71). Keputusan mengutamakan tampilan awal dicatat pada [ADR-016](ADR-016-startup-responsif.md).

## Alur jadwal salat dan parsing JSON

1. Controller memanggil `PrayerRepository.load()` untuk kota terpilih.
2. Repository memakai cache SQLite bila data masih cukup baru. Jika perlu memperbarui, `PrayerApi` memanggil AlAdhan dengan lintang, bujur, metode perhitungan, tahun, dan bulan.
3. Dio mengubah respons JSON menjadi Map/List Dart. Kode memeriksa kode HTTP/logika respons, bentuk `data`, jumlah hari, tanggal, dan zona waktu. `PrayerDay.fromApi()` memetakan lima waktu salat menjadi model.
4. Hasil valid disimpan ke SQLite. Jika jaringan/API gagal, repository berusaha menampilkan cache yang tersedia dan mengembalikan pesan peringatan.
5. Beranda dan halaman Salat mengamati `prayerFuture` dengan `FutureBuilder`, sehingga dapat menampilkan proses memuat, data, keadaan kosong, atau error.

Lokasi: [prayer_repository.dart:15](../lib/features/prayer/prayer_repository.dart#L15), [prayer_repository.dart:27](../lib/features/prayer/prayer_repository.dart#L27), [prayer_repository.dart:117](../lib/features/prayer/prayer_repository.dart#L117), [prayer_models.dart:59](../lib/features/prayer/prayer_models.dart#L59), [home_page.dart:258](../lib/features/prayer/home_page.dart#L258), [prayer_page.dart:111](../lib/features/prayer/prayer_page.dart#L111).

Kota saat ini dipilih dari daftar koordinat di `City.supported` pada [prayer_models.dart:18](../lib/features/prayer/prayer_models.dart#L18); implementasi ini belum memakai GPS otomatis.

## Alur REST API agenda (CRUD)

```text
ActivityForm / AgendaPage
  → AppController.saveActivity/deleteActivity
  → DioActivityApi (JSON melalui HTTP)
  → backend/index.php (json_decode, validasi, PDO)
  → MariaDB/MySQL
  ← JSON balasan
  → model Activity dan cache SQLite
  → ReminderScheduler dan UI diperbarui
```

- Form menghasilkan model `Activity`. Model memiliki konversi terpisah untuk SQLite (`toMap`/`fromMap`) dan API (`toApiJson`/`fromApiJson`): [activity.dart:25](../lib/features/agenda/activity.dart#L25), [activity.dart:56](../lib/features/agenda/activity.dart#L56), [activity.dart:73](../lib/features/agenda/activity.dart#L73).
- Klien Dio mengambil daftar, mengirim POST/PUT, menghapus dengan DELETE, dan memeriksa struktur JSON: [activity_api.dart:22](../lib/features/agenda/activity_api.dart#L22), [activity_api.dart:76](../lib/features/agenda/activity_api.dart#L76), [activity_api.dart:97](../lib/features/agenda/activity_api.dart#L97), [activity_api.dart:116](../lib/features/agenda/activity_api.dart#L116).
- PHP membaca body JSON di [backend/index.php:54](../backend/index.php#L54), memvalidasi isian, lalu membuat koneksi PDO/prepared statement di sekitar [backend/index.php:149](../backend/index.php#L149). GET/POST/PUT/DELETE berada mulai [backend/index.php:155](../backend/index.php#L155). Balasan JSON dibuat di [backend/index.php:11](../backend/index.php#L11).
- Controller memilih alur server untuk kegiatan server/kegiatan masjid saat API tersedia; ibadah pribadi dan kegiatan lokal tetap di SQLite: [app_controller.dart:194](../lib/app/app_controller.dart#L194). Data server yang berhasil dibaca juga direkonsiliasi ke cache lokal.
- Jadwal salat AlAdhan **tidak** menjadi CRUD agenda. Ia adalah layanan terpisah untuk membaca waktu salat.

## Alur OCR poster

Pengguna memilih kamera atau galeri, gambar diproses dengan ML Kit Text Recognition Latin di perangkat, hasil teks ditampilkan agar pengguna memilih/mengoreksi isian, lalu formulir disimpan setelah data diperiksa. OCR tidak otomatis menjamin tanggal/jam/tempat benar dan gambar tidak dikirim sebagai gambar ke API.

Lokasi: [activity_form.dart:92](../lib/features/agenda/activity_form.dart#L92), [activity_form.dart:145](../lib/features/agenda/activity_form.dart#L145), dan simpan formulir di sekitar `ActivityForm.save()` dalam file yang sama. Fitur ini memakai `google_mlkit_text_recognition` dan `image_picker`.

## Alur pengingat dan pekerjaan latar

Controller meminta `ReminderScheduler` menyusun ulang job berdasarkan jadwal salat, pengaturan, agenda, dan waktu sekarang. Job dicatat di tabel `notification_jobs`, lalu diterapkan/dibatalkan melalui `NotificationService`. Notifikasi terjadwal memakai `zonedSchedule()` dan kanal Android; bila penjadwalan suara adzan gagal, kode mencoba kanal alarm sistem. WorkManager dipakai untuk penyegaran yang boleh ditunda, bukan sebagai jaminan bunyi tepat pada detik tertentu.

Lokasi: [reminder_scheduler.dart:75](../lib/core/notifications/reminder_scheduler.dart#L75), [reminder_scheduler.dart:82](../lib/core/notifications/reminder_scheduler.dart#L82), [notification_service.dart:77](../lib/core/notifications/notification_service.dart#L77), [notification_service.dart:150](../lib/core/notifications/notification_service.dart#L150), [background_service.dart](../lib/core/background/background_service.dart).

## Jika diminta mengubah sesuatu

### Mengganti warna tema

1. Buka `lib/app/theme.dart`.
2. Ubah warna dasar `forest`, `gold`, dan `cream` serta warna di `ColorScheme.fromSeed` bila perlu. Awal definisi ada di [theme.dart:3](../lib/app/theme.dart#L3).
3. Jalankan `flutter analyze`, test yang sesuai, kemudian jalankan aplikasi pada terang dan gelap. Warna komponen yang ditulis langsung di widget mungkin perlu diselaraskan juga; utamakan warna dari `Theme.of(context).colorScheme`.

### Mengganti ikon/logo aplikasi

“Logo” dapat berarti ikon launcher, logo di dalam layar, atau gambar splash; lokasinya berbeda.

1. Untuk ikon Android, ganti aset `android/app/src/main/res/mipmap-*` pada setiap kepadatan dengan nama resource yang sama, biasanya `ic_launcher`. Manifest menunjuk ke `@mipmap/ic_launcher` di [AndroidManifest.xml:7](../android/app/src/main/AndroidManifest.xml#L7).
2. Untuk ikon web/PWA, ganti berkas di `web/icons/` dan pastikan nama/ukuran cocok dengan daftar di [web/manifest.json:11](../web/manifest.json#L11).
3. Untuk iOS, ganti gambar yang terdaftar pada `ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json`.
4. Untuk Windows, ikon executable memakai `windows/runner/resources/app_icon.ico`, direferensikan oleh `windows/runner/Runner.rc`.
5. Splash Android berada di drawable, misalnya `android/app/src/main/res/drawable/launch_background.xml`; mengubah splash tidak sama dengan mengubah ikon aplikasi.
6. Build ulang dan pasang ulang aplikasi. Launcher Android kadang menyimpan cache ikon lama.

### Mengubah skema SQLite lokal

Jangan hanya mengubah `CREATE TABLE`, karena database pengguna lama sudah tersimpan di perangkat.

1. Cadangkan data dan tentukan perubahan kolom/tabel.
2. Naikkan `version` pada `AppDatabase.open()` di [app_database.dart:16](../lib/core/database/app_database.dart#L16), sekarang versi 2.
3. Tambahkan migrasi bertahap di callback `onUpgrade` pada [app_database.dart:24](../lib/core/database/app_database.dart#L24), misalnya `if (oldVersion < 3) { ALTER TABLE ... }`. Jangan menghapus database atau tabel yang berisi data pengguna.
4. Perbarui `createSchema()` untuk instalasi baru di [app_database.dart:37](../lib/core/database/app_database.dart#L37).
5. Perbarui pemetaan model `Activity`/`PrayerDay`, semua query/simpan, dan test database yang relevan.
6. Uji dua jalur: instalasi baru (onCreate) dan data versi sebelumnya (onUpgrade). Pastikan data lama tetap terbaca.

### Mengubah tabel backend MySQL/MariaDB

SQLite HP dan MariaDB server adalah dua database berbeda; perubahan satu tidak otomatis mengubah yang lain.

1. Perbarui skema awal `backend/database.sql` untuk instalasi baru.
2. Untuk server yang sudah berjalan, buat migrasi SQL terpisah dengan `ALTER TABLE` setelah backup, jangan mengandalkan menjalankan ulang `CREATE TABLE IF NOT EXISTS` untuk menambah kolom.
3. Perbarui validasi dan perintah SQL PDO di `backend/index.php`.
4. Perbarui `Activity.toApiJson/fromApiJson`, klien Dio, serta validasi respons jika bentuk JSON ikut berubah.
5. Perbarui test/API docs dan uji GET, POST, PUT, DELETE. Jangan unggah `backend/config.php`; contoh aman ada di `backend/config.php.example`.

### Mengubah URL backend

Alamat agenda dibaca dari `ACTIVITY_API_BASE_URL` di [activity_api.dart:126](../lib/features/agenda/activity_api.dart#L126). Nilai dapat diberikan saat menjalankan/build dengan `--dart-define=ACTIVITY_API_BASE_URL=...`. Default browser dan emulator berbeda; perangkat fisik perlu alamat IPv4 laptop atau metode port-forwarding yang sesuai.

### Menambah layar/fitur

1. Pilih folder fitur yang sesuai di `lib/features/` dan buat widget halaman/form.
2. Letakkan data domain pada model yang sesuai, jangan menyimpan aturan konversi JSON di widget bila dapat ditempatkan di model/klien API.
3. Tambahkan operasi ke controller atau repository/service yang tepat; UI hanya mengirim aksi dan menampilkan state.
4. Jika data disimpan, perbarui database/migrasi dan tes.
5. Jika pengingat berubah, perbarui planner/scheduler dan tes notifikasi.
6. Tambahkan navigasi pada shell aplikasi di `lib/app/app.dart`.

## Contoh jawaban saat presentasi

**“Arsitektur apa yang dipakai?”**  
“Feature-first berlapis dengan GetX controller. Halaman berada per fitur, AppController mengoordinasikan state, model mewakili data, dan repository/klien/service menangani database, REST API, OCR, notifikasi, serta pekerjaan latar. Ini punya unsur MVC, tetapi bukan MVC klasik murni.”

**“Di mana warna tema diganti?”**  
“Di `lib/app/theme.dart`, mulai konstanta warna di baris 3 dan fungsi `ibadahTheme()` di baris 7. Setelah itu saya cek layar terang dan gelap karena beberapa widget dapat memakai warna langsung.”

**“Kalau tambah kolom database, apa yang dilakukan?”**  
“Saya ubah versi database dan migrasi `onUpgrade`, perbarui skema `createSchema`, pemetaan model, query, dan test. Jika kolom juga disimpan server, saya migrasikan MariaDB secara terpisah dan memperbarui validasi/PDO serta format JSON. Saya tidak menghapus database pengguna.”

**“REST API dan JSON ada di mana?”**  
“Klien Flutter ada di `lib/features/agenda/activity_api.dart`; konversi model di `activity.dart`. PHP mengurai JSON dengan `json_decode`, memvalidasi lalu menjalankan CRUD PDO di `backend/index.php` dan membalas JSON dengan `json_encode`.”

**“Apakah aplikasi menggunakan GPS, QR, BLoC, atau Riverpod?”**  
“Versi ini menggunakan daftar koordinat kota tetap, ML Kit Text Recognition untuk OCR poster, GetX plus `setState`, dan bukan QR, BLoC, atau Riverpod.”

## Pemeriksaan setelah perubahan

```powershell
flutter analyze
flutter test
```

Jalankan juga skenario manual yang terdampak pada perangkat. Bila test UI/golden gagal, baca assertion pertama dan perbandingan aktual/expected; jangan langsung memperbarui golden sebelum memastikan perubahan tampilan memang disengaja. Status hasil uji yang diketahui dicatat di [docs/VALIDATION.md](VALIDATION.md) dan [test-case](TEST-CASE-DAN-NARASI-PRESENTASI.md).
