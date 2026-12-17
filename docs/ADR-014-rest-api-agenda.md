# ADR-014: REST API untuk CRUD agenda masjid

- **Status:** Diterima dan diimplementasikan sebagai prototipe lokal
- **Tanggal:** 17 Desember 2026
- **Menggantikan:** Sebagian keputusan ADR-003 (agenda lokal saja) dan catatan ADR-013 (backend bersama ditunda)

## Konteks

Pedoman tugas mewajibkan backend REST API dan CRUD untuk data aplikasi. Sebelumnya, aplikasi mengambil jadwal salat dengan `GET` AlAdhan, sedangkan agenda dikelola sepenuhnya di SQLite HP. AlAdhan tidak menyimpan agenda aplikasi.

## Keputusan

Tambahkan REST API PHP dengan PDO dan MariaDB/MySQL untuk kegiatan agenda, serta gunakan Dio sebagai klien Flutter. XAMPP adalah lingkungan pengembangan lokal yang disarankan, bukan ketergantungan wajib. AlAdhan tetap menjadi API terpisah untuk jadwal salat.

Endpoint agenda menyediakan `GET` daftar/detail, `POST`, `PUT`, dan `DELETE`. API memvalidasi data, memakai prepared statements, dan mengembalikan JSON. Database MariaDB menyimpan waktu mulai sebagai epoch UTC milidetik dan menyimpan zona IANA secara terpisah.

SQLite di HP dipertahankan sebagai cache agar penjadwalan notifikasi yang sudah ada tetap bekerja. ID lokal SQLite dipisahkan dari ID server. Ibadah pribadi, baris lama, dan kegiatan yang dibuat saat API tidak tersedia tetap lokal dan tidak dikirim otomatis. Kegiatan server yang sedang offline bersifat baca-saja hingga sambungan pulih.

## Alasan

- Memenuhi unsur REST CRUD backend tanpa mengganti API jadwal salat.
- PDO prepared statements dan validasi server mengurangi risiko SQL injection dan data tidak valid.
- Cache SQLite mempertahankan alur notifikasi lokal Android.
- Tidak mengunggah data pribadi/lama tanpa persetujuan atau sinkronisasi yang jelas.
- XAMPP memungkinkan latihan dan demo tanpa layanan hosting.

## Konsekuensi dan batasan

- Apache dan MySQL harus aktif agar CRUD kegiatan baru memakai server.
- Emulator memakai `10.0.2.2`; HP fisik memakai IPv4 laptop pada jaringan yang sama. Browser HP dapat dipakai untuk mengecek endpoint.
- Data lama/lokal tidak disinkronkan otomatis; label HP/SERVER di agenda menjelaskan asal penyimpanan.
- Belum ada autentikasi. API saat ini hanya untuk demo lokal; jangan dipublikasikan atau dihosting terbuka.
- Android debug mengizinkan HTTP untuk XAMPP lokal. Deployment perlu HTTPS dan konfigurasi produksi yang aman.
- Database dan tabel berhasil dibuat serta kolomnya diverifikasi melalui phpMyAdmin lokal. Backend sudah dipasang pada `C:\xampp\htdocs\pengingat-api`, dan uji `POST`/`GET`/`PUT`/`DELETE` berhasil; baris uji dibersihkan sesudahnya.

## Verifikasi

Hasil validasi PHP dan skema MariaDB, uji CRUD lokal, serta pemeriksaan Flutter yang belum dapat dijalankan dicatat pada `VALIDATION.md`. Hanya pemeriksaan yang benar-benar dijalankan dan berhasil yang diberi status lulus.
