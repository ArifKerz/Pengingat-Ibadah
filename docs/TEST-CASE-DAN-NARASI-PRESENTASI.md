# Test Case dan Narasi Presentasi Ruang Ibadah

Dokumen ini memisahkan hasil yang sudah tercatat dari pengujian manual yang belum dilakukan. Jangan menyebut tes lulus sebelum skenario benar-benar dicoba.

## Pemetaan terhadap pedoman

| Ketentuan | Implementasi dan bukti | Status/batasan |
| --- | --- | --- |
| Aplikasi Android | Flutter Android, `lib/main.dart`, folder `android/` | Tersedia; web adalah jalur tambahan dengan kemampuan native terbatas. |
| Google ML Kit | Text Recognition Latin dalam `lib/features/agenda/activity_form.dart`, fungsi `recognize()` | OCR berjalan di Android. Akurasi bergantung foto dan teks Latin. |
| Hasil ML Kit digunakan | Pengguna memilih baris OCR untuk judul atau menyalin teks ke catatan; tanggal/jam/zona dikonfirmasi sebelum simpan | Memenuhi alur pengolahan; tanggal/jam tidak ditebak otomatis. Foto tidak diunggah. |
| REST API | API agenda PHP/PDO (`backend/index.php`, klien `activity_api.dart`); AlAdhan adalah layanan berbeda | Agenda masjid memakai REST CRUD. AlAdhan hanya mengambil jadwal salat. |
| CRUD dan database | POST/GET/PUT/DELETE untuk agenda masjid; MariaDB XAMPP di server dan SQLite cache/lokal di HP | Kegiatan pribadi tetap lokal. Kegiatan lokal saat offline tidak otomatis diunggah. |
| Validasi dan error handling | Validasi form, konfirmasi data OCR, timeout API, pesan koneksi/JSON dan status cache | Ada pada kode; perlu diuji manual pada HP. |
| Uji dan dokumentasi | Tes planner/database, catatan validasi, ADR-014/015/016, dokumen ini | Beberapa tes otomatis tercatat lulus sebelum perubahan terakhir; lihat catatan validasi di bawah. |

### Alur utama

```text
Poster → kamera/galeri → ML Kit membaca teks lokal → pengguna memilih dan memeriksa
→ REST API PHP (agenda masjid) → MariaDB; cache lokal/pengingat → SQLite HP

AlAdhan REST API → waktu salat → cache SQLite → notifikasi Android
```

Foto poster tidak dikirim. Yang dikirim ke API hanya data agenda setelah pengguna menyimpan. Ibadah pribadi tetap di HP. Backend belum memiliki autentikasi dan hanya layak untuk demo lokal.

## Persiapan

1. Bangun APK dari source terbaru; APK debug yang sudah ada sebelum perubahan ini tidak memuat demo terjadwal, perbaikan dropdown, penghapusan TTS, dan optimasi startup.
2. Siapkan Oppo Reno 3, tanggal/jam otomatis, serta Wi-Fi bersama laptop.
3. Untuk agenda server, hidupkan Apache dan MySQL di XAMPP. Buka dari browser HP `http://IPV4-LAPTOP/pengingat-api/api/activities`, dengan IP laptop yang benar. Harus muncul JSON.
4. Izinkan notifikasi dan alarm tepat waktu. Catat volume alarm, mode senyap, Jangan Ganggu, kanal, dan pengaturan baterai karena Android dapat menunda/membisukan bunyi.
5. Siapkan poster kegiatan dengan tulisan Latin yang jelas untuk tes OCR.

## Test case manual

| ID | Langkah | Hasil yang diharapkan | Hasil aktual |
| --- | --- | --- | --- |
| TC-01 Startup offline | Matikan XAMPP, buka aplikasi. | Layar tetap terbuka memakai data lokal/cache; status agenda menunjukkan server tidak tersambung. | Belum diuji di Oppo. |
| TC-02 API Read | Hidupkan XAMPP; buka endpoint agenda dari browser HP dan muat halaman Agenda. | Endpoint memberi JSON; agenda server terlihat di aplikasi. | Ulangi pada jaringan demo. |
| TC-03 Create | Buat kegiatan kategori “Kegiatan masjid”, isi wajib, simpan; cek phpMyAdmin. | Data muncul di aplikasi dan tabel MariaDB. | Ulangi. |
| TC-04 Update | Edit judul/tempat kegiatan server; simpan dan cek DB. | PUT berhasil; nilai baru terlihat di aplikasi/DB. | Ulangi. |
| TC-05 Delete | Hapus kegiatan server. | DELETE berhasil dan data hilang dari daftar/DB. | Ulangi. |
| TC-06 Pribadi/lokal | Buat “Ibadah pribadi”; matikan jaringan; buka ulang. | Tersimpan di SQLite HP, tidak dikirim ke server dan tidak hilang. | Ulangi. |
| TC-07 OCR jelas | Baca poster dari kamera/galeri, pilih hasil untuk judul, salin teks ke catatan, periksa tanggal/jam/zona dan simpan. | OCR tampil; pengguna memilih/mengoreksi data; konfirmasi wajib sebelum simpan. Agenda masjid tersimpan melalui API jika online. | Belum diuji di Oppo. |
| TC-08 OCR gagal/izin | Coba poster buram/kosong atau tolak izin kamera. | Pesan jelas; form manual tetap dapat dipakai; tidak crash. | Belum diuji. |
| TC-09 Validasi | Kosongkan judul/tempat atau jangan konfirmasi waktu hasil OCR. Tekan Simpan. | Data tidak tersimpan dan field yang perlu diperbaiki ditunjukkan. | Uji manual. |
| TC-10 Jadwal API | Pilih kota/zona, buka tab Salat; cocokkan tanggal dan waktu dengan respons AlAdhan hari itu. | Jadwal mengikuti pusat kota pilihan; jelaskan bahwa ini bukan GPS dan dapat berbeda dari acuan masjid. | Uji ulang. |
| TC-11 Jeda salat | Pilih “1 menit sebelum waktu salat”; pastikan jadwal salat masa depan masuk ke jendela 7 hari. | Notifikasi salat aktif dijadwalkan satu menit sebelumnya; ubah setting lalu periksa rekonsiliasi. | Belum diuji di Oppo. |
| TC-12 Demo Subuh | Pengaturan → Suara pengingat salat → pilih Abdul Basit → “Uji pengingat berbunyi 1 menit lagi”; tunggu. | Notifikasi nyata muncul kira-kira satu menit kemudian lewat kanal Subuh. | Belum diuji; wajib tes perangkat. |
| TC-13 Demo salat lain | Ulangi TC-12 dengan Assem Bukhrare. | Notifikasi memakai kanal dan suara Assem. | Belum diuji. |
| TC-14 Demo alarm HP | Pilih “Alarm bawaan HP” dan jadwalkan uji. | Notifikasi menggunakan suara alarm default Android. | Belum diuji. |
| TC-15 Kanal/izin | Matikan izin atau kanal, aktifkan Jangan Ganggu, lalu uji ulang. | Aplikasi mengikuti kendali Android dan tidak mengklaim suara pasti terdengar. | Belum diuji. |
| TC-16 Agenda reminder | Buat kegiatan beberapa menit ke depan, aktifkan reminder dan pengulangan; buka notifikasi pertama. | Reminder pertama muncul; membuka notifikasi menghentikan pengulangan tersisa (maksimal lima ulangan). | Planner otomatis pernah lulus; uji fisik belum. |
| TC-17 Tampilan | Pada Oppo, scroll Pengaturan ke dropdown suara; pilih semua item. | Label tidak meluber ke luar kotak; label panjang terpotong rapi. | Belum diuji setelah perbaikan. |
| TC-18 Startup lambat/API mati | Buka aplikasi dengan API hidup lalu mati; ukur cold start dan pembukaan berikutnya. | UI muncul dari data lokal sebelum sinkronisasi; catat waktu aktual tanpa menjanjikan durasi tertentu. | Belum diuji setelah optimasi. |
| TC-19 Restart/baterai | Reboot HP, buka aplikasi, cek izin dan jadwal; ulangi dengan optimasi baterai aktif/nonaktif. | Status jadwal/izin dapat diperiksa; catat perilaku spesifik Oppo. | Belum diuji. |

Catat tanggal, model dan Android, jaringan, izin alarm/notifikasi, mode suara, hasil, serta bukti layar untuk setiap tes.

## Status pemeriksaan yang diketahui

- Sebelum perubahan terbaru, `flutter analyze` tercatat lulus dan 16 tes planner/database terfokus tercatat lulus.
- `flutter test` penuh sebelumnya memiliki empat kegagalan widget/golden; detailnya ada di `docs/VALIDATION.md`. Jangan menyatakan semua tes lulus.
- CRUD PHP/MariaDB melalui XAMPP pernah diuji end-to-end dengan POST, GET, PUT, DELETE; data uji dihapus kembali.
- Pembaruan terbaru (startup, dropdown, jeda, demo satu menit, penghapusan TTS) belum dapat dianalisis/dibangun ulang pada sesi ini: Dart CLI melaporkan `Platform.resolvedExecutable` null dan proses Flutter build tidak selesai. APK yang sudah ada bukan build dari source terbaru.
- OCR, suara notifikasi, demo satu menit, dan optimasi startup belum dibuktikan di Oppo Reno 3. Jalankan tes manual di atas sebelum menyatakan final lulus.

## Naskah presentasi

### Pembukaan

“Assalamu’alaikum warahmatullahi wabarakatuh. Kami memperkenalkan Ruang Ibadah, aplikasi pengingat jadwal ibadah dan kegiatan masjid. Permasalahan yang kami angkat adalah pengguna perlu melihat jadwal salat dan agenda kegiatan di satu tempat, sekaligus menerima pengingat. Tujuan aplikasi adalah membantu mengatur waktu; jadwal aplikasi tetap perlu dicocokkan dengan acuan masjid setempat.”

### Fitur dan ML Kit

“Pengguna dapat memilih wilayah jadwal, melihat lima waktu salat, membuat agenda, mengatur notifikasi, serta membaca teks poster kegiatan. Fitur ML menggunakan Google ML Kit Text Recognition dengan skrip Latin. Pengguna memilih foto dari kamera atau galeri; ML Kit membaca teks di perangkat. Hasilnya diolah menjadi pilihan untuk judul atau catatan. Pengguna tetap memeriksa tempat, kategori, tanggal, jam, dan zona waktu serta mengonfirmasi tanggal/jam sebelum simpan. Jadi OCR membantu pembuatan agenda dan tidak hanya menampilkan teks. Foto tidak dikirim ke server.”

### REST API, CRUD, dan database

“Ada dua layanan berbeda. AlAdhan REST API dipakai untuk mengambil waktu salat, bukan menyimpan agenda. Untuk agenda masjid kami membuat REST API PHP/PDO dengan operasi Create melalui POST, Read melalui GET, Update melalui PUT, dan Delete melalui DELETE. MariaDB di XAMPP menyimpan kegiatan server. SQLite di HP menyimpan cache agenda dan data lokal agar aplikasi dapat menampilkan agenda serta menyiapkan pengingat. Ibadah pribadi tetap lokal. Kegiatan lokal yang dibuat saat offline belum tersinkron otomatis. Backend belum punya login, sehingga hanya untuk demo lokal dan belum aman untuk dipasang terbuka di internet.”

### Demo aplikasi

“Pertama saya tunjukkan Beranda, lokasi, tanggal, dan hitung mundur jadwal. Di tab Salat saya tunjukkan daftar waktu dan status pengingat. Berikutnya di Agenda saya menambah satu kegiatan masjid, mengisi waktu dan tempat, menyimpan, lalu memperlihatkan datanya di aplikasi serta di tabel MariaDB melalui phpMyAdmin.”

“Sekarang saya mencoba ML Kit. Saya pilih Baca teks dari poster, lalu memilih gambar. Setelah hasil muncul, saya pilih satu baris sebagai judul, salin teks yang diperlukan ke catatan, kemudian memeriksa tanggal, jam, tempat, kategori, dan zona. Saya konfirmasi waktu dan simpan. Bila hasil foto kurang jelas, data dapat diperbaiki atau dimasukkan manual.”

“Di Pengaturan suara, saya memilih kapan pengingat salat berbunyi: tepat saat masuk waktu atau beberapa menit sebelumnya. Suara Subuh memakai rekaman Abdul Basit; Zuhur, Asar, Magrib, dan Isya memakai Assem Bukhrare. Untuk menguji notifikasi sungguhan, saya memilih suara demo dan menekan Uji pengingat berbunyi 1 menit lagi. Kami menunggu notifikasi muncul. Hasilnya dipengaruhi izin alarm/notifikasi, volume, mode senyap, Jangan Ganggu, pengaturan kanal, dan baterai HP.”

### ADR dan alasan rancangan

“Keputusan teknis kami dokumentasikan dengan ADR. ADR-014 memisahkan API agenda dari API jadwal salat, menetapkan CRUD PHP/MariaDB, cache SQLite, dan aturan data lokal. ADR-015 memilih kanal notifikasi yang terpisah untuk Subuh, salat lain, alarm sistem, dan agenda, serta mengikuti kontrol suara Android. Pengingat salat dapat berbunyi tepat waktu atau 1, 5, 10, 15, atau 30 menit sebelumnya; demo satu menit menguji kanal suara terpilih. TTS nama kegiatan dihapus, sedangkan nama agenda tetap ditampilkan sebagai teks notifikasi. ADR-016 memindahkan sinkronisasi server, rekonsiliasi notifikasi, dan pendaftaran WorkManager ke proses setelah UI awal ditampilkan, supaya tampilan tidak menunggu jaringan.”

### Pengujian, batasan, dan penutup

“Pengujian yang direncanakan mencakup CRUD, validasi, server terputus, OCR jelas dan buram, jadwal, suara satu menit, kanal notifikasi, pengulangan agenda, restart, dan ukuran layar. Sebelum pembaruan terakhir, analisis kode dan 16 tes planner/database tercatat lulus. Empat tes UI/golden pada suite penuh sebelumnya masih gagal. Perubahan terakhir belum berhasil dibangun ulang di lingkungan ini, dan suara/OCR belum diverifikasi pada Oppo Reno 3. Karena itu kami tidak mengklaim semua tes lulus.”

“Batasan lainnya: jadwal menggunakan pusat kota pilihan, bukan GPS; jadwal dapat berbeda dari masjid; agenda server lokal memerlukan XAMPP dan jaringan; backend belum memiliki autentikasi; Android dapat membatasi suara atau waktu notifikasi. Demikian demonstrasi Ruang Ibadah. Terima kasih. Wassalamu’alaikum warahmatullahi wabarakatuh.”

### Urutan demo langsung

1. Beranda dan hitung mundur.
2. Tab Salat dan status notifikasi.
3. Tambah agenda server, lalu tunjukkan row phpMyAdmin.
4. Pindai poster, pilih teks, konfirmasi waktu, lalu simpan.
5. Pilih jeda dan suara, jadwalkan demo satu menit.
6. Tunjukkan hasil koneksi/error serta batasan sistem dengan jujur.
