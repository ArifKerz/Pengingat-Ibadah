# API kegiatan masjid

Dokumen ini menjelaskan backend PHP/MariaDB yang menyimpan kegiatan agenda melalui REST API. API jadwal salat AlAdhan tetap terpisah dan hanya dipakai untuk mengambil waktu salat.

## Menyiapkan XAMPP di Windows

1. Buka **XAMPP Control Panel**, lalu tekan **Start** untuk **Apache** dan **MySQL**.
2. Buka `http://localhost/phpmyadmin/` di browser. Pada tab **Basis data**, buat database bernama `pengingat_ibadah` dengan collation `utf8mb4_unicode_ci`.
3. Klik `pengingat_ibadah` di panel kiri agar database itu terpilih. Buka tab **Import**, pilih berkas `backend/database.sql` dari folder proyek, lalu tekan **Import**. Berkas itu membuat tabel `activities`; tabel yang sudah ada tidak dikosongkan atau dihapus.
4. Salin seluruh folder `backend` ke `C:\xampp\htdocs\pengingat-api`. Pastikan file akhirnya ada di `C:\xampp\htdocs\pengingat-api\index.php` dan `.htaccess`.
5. Di folder salinan tersebut, salin `config.php.example` menjadi `config.php`. Isian bawaan cocok untuk instalasi XAMPP lokal yang memakai MySQL `root` tanpa kata sandi. Jika akun MySQL-mu berbeda, ubah `username` dan `password` di `config.php`.
6. Buka `http://localhost/pengingat-api/api/activities`. Sebelum ada kegiatan, jawaban yang diharapkan adalah JSON `{"data":[]}`. Jika muncul kesalahan konfigurasi, periksa langkah 5; jika muncul kesalahan database, pastikan MySQL berjalan dan impor SQL berhasil.

Jika URL mengembalikan 404, pastikan Apache mengizinkan `.htaccess` dan modul `mod_rewrite` aktif, lalu restart Apache. Folder backend tidak perlu disalin ke `htdocs` proyek Flutter; XAMPP memakai salinan di atas.

## Menghubungkan aplikasi Android

Untuk **emulator Android bawaan Android Studio**, jalankan aplikasi dari folder `pengingatsolat`. Alamat default API sudah memakai `http://10.0.2.2/pengingat-api/api`; `10.0.2.2` adalah alamat khusus emulator untuk menjangkau `localhost` laptop. Jalankan konfigurasi Flutter debug seperti biasa setelah Apache dan MySQL aktif.

Untuk **HP fisik**, `localhost` pada HP berarti HP itu sendiri. Pastikan HP dan laptop memakai Wi-Fi yang sama, lalu cari **IPv4 Address** laptop dengan `ipconfig` pada Windows. Jalankan aplikasi dengan alamat IPv4 laptop, misalnya bentuknya:

```powershell
& 'D:\flutter\bin\flutter.bat' run -d <device-id> --dart-define=ACTIVITY_API_BASE_URL=http://<IPv4-laptop>/pengingat-api/api
```

Ganti `<device-id>` dan `<IPv4-laptop>` dengan nilai yang benar-benar tampil di perangkatmu; jangan mengetik tanda `< >`. Jika HP tidak dapat membuka `http://<IPv4-laptop>/pengingat-api/api/activities` di browsernya, izinkan Apache di Windows Firewall untuk jaringan **Private** dan periksa bahwa Wi-Fi tidak mengisolasi perangkat. HP dapat melihat `localhost` laptop hanya melalui alamat IPv4 laptop.

Untuk **Chrome**, alamat default adalah `http://localhost/pengingat-api/api`. PHP API mengirim header CORS untuk pengujian lokal lintas port. Konfigurasi itu terbuka untuk demo lokal dan perlu dibatasi sebelum server dipasang di internet.

Alamat dapat diganti saat menjalankan/build melalui `--dart-define=ACTIVITY_API_BASE_URL=...`. Jangan tambahkan `/activities` di akhir alamat dasar.

## Endpoint dan bentuk data

Semua endpoint memakai awalan `/api/activities`. Body dan balasan berupa JSON UTF-8. Waktu `starts_at` adalah jumlah milidetik sejak epoch UTC, sama dengan nilai yang dikirim Flutter.

| Metode | Alamat | Fungsi | Sukses |
| --- | --- | --- | --- |
| `GET` | `/api/activities` | Membaca semua kegiatan | `200` |
| `GET` | `/api/activities/{id}` | Membaca satu kegiatan | `200`, atau `404` |
| `POST` | `/api/activities` | Membuat kegiatan | `201` |
| `PUT` | `/api/activities/{id}` | Mengganti data kegiatan | `200`, atau `404` |
| `DELETE` | `/api/activities/{id}` | Menghapus kegiatan | `200`, atau `404` |

Contoh body `POST`/`PUT`:

```json
{
  "title": "Kajian selepas Magrib",
  "category": "Kajian",
  "place": "Masjid Al-Ikhlas",
  "starts_at": 1797467400000,
  "timezone": "Asia/Makassar",
  "notes": "Pintu samping dibuka",
  "offset_minutes": 15,
  "reminder": true,
  "completed": false,
  "origin": "manual"
}
```

Nilai kategori yang diterima API: `Kegiatan masjid`, `Kajian`, dan `Sosial`. **Ibadah pribadi tetap lokal di HP** dan tidak dikirim ke backend. Jeda pengingat yang diterima: `0`, `5`, `10`, `15`, `30`, atau `60` menit. API memvalidasi isian dan menggunakan prepared statement untuk query SQL. Kesalahan dikembalikan sebagai `{"error":{"code":"...","message":"..."}}`.

## Cara penyimpanan di aplikasi

Agenda masjid dari server di-cache di SQLite HP karena pengingat Android membaca jadwal dari database lokal. Baris lama/lokal dan ibadah pribadi tetap ditandai **HP** dan tidak otomatis diunggah. Kegiatan masjid baru dikirim ke API saat tersambung; jika server tidak tersambung, kegiatan baru disimpan di HP. Data berlabel **SERVER** memerlukan koneksi untuk diedit/dihapus. Tidak ada sinkronisasi otomatis untuk item lokal yang dibuat saat offline.

Versi ini tidak memiliki login maupun hak akses pengguna. Jalankan hanya di laptop/jaringan lokal untuk demo kelas; siapa pun yang dapat mengakses alamat API dapat membaca dan mengubah daftar di server. Jangan mengekspos endpoint ini ke internet sebelum menambahkan autentikasi, membatasi CORS, dan memakai HTTPS.

## Berkas utama

- `backend/index.php`: routing, validasi JSON, CRUD dengan PDO.
- `backend/database.sql`: pembuatan database/tabel MariaDB.
- `backend/config.php.example`: contoh koneksi lokal; salin menjadi `config.php` di salinan XAMPP.
- `lib/features/agenda/activity_api.dart`: klien Dio Flutter.
- `lib/app/app_controller.dart`: pemuatan, cache lokal, dan operasi agenda.
