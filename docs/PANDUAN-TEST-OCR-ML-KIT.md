# Panduan Tes OCR ML Kit

## Yang benar-benar ada di aplikasi

Aplikasi saat ini memakai **Google ML Kit Text Recognition (Latin)** untuk membaca tulisan pada poster. Fitur ini adalah OCR (*optical character recognition*): gambar tulisan diubah menjadi teks yang dapat dipilih. Kodenya ada di [`activity_form.dart`](../lib/features/agenda/activity_form.dart), pada alur `scanPoster()` dan `recognize()`.

**Pemindai QR belum dibuat.** Di source saat ini hanya ada dependency Text Recognition; belum ada Barcode Scanning atau alur yang membaca isi QR. Jadi jangan berharap gambar yang hanya berisi QR akan menampilkan tautan/kode. QR perlu fitur dan tes terpisah.

## Sebelum mencoba

1. Jalankan aplikasi di **HP Android atau emulator Android**. Pemindaian poster tidak tersedia saat aplikasi dibuka di Chrome/web.
2. Simpan salah satu gambar contoh di bawah ke HP. Kalau file dibuka di laptop, unduh lalu kirim ke HP lewat kabel USB, Drive, atau cara pemindahan file yang biasa dipakai.
3. Untuk menguji pembacaan gambar saja, XAMPP/API tidak perlu aktif. Pilih kategori **Ibadah pribadi** saat menyimpan supaya tidak perlu mengirim agenda ke server.

## Cara mencoba dari galeri

1. Buka tab **Agenda** lalu tekan **Tambah kegiatan**.
2. Tekan **Baca teks dari poster**.
3. Pilih **Pilih dari galeri**, lalu pilih `contoh-ocr-jelas.png`.
4. Tunggu sampai bagian **Hasil pembacaan poster** muncul. Aplikasi menampilkan teks per baris.
5. Ketuk baris `Kajian Akhlak Remaja` untuk mengisinya sebagai nama kegiatan. Tombol **Salin seluruh teks ke catatan** menyalin semua teks yang terbaca ke kolom catatan.
6. Isi atau periksa kategori, tempat, tanggal, jam, dan zona waktu sendiri. OCR pada aplikasi **tidak mengisi tanggal dan jam secara otomatis**.
7. Centang **Tanggal, jam, dan zona waktu sudah saya periksa**, lalu simpan bila ingin menguji penyimpanan juga.

## Contoh untuk dicoba

- [Poster jelas — tes utama](contoh-ocr/contoh-ocr-jelas.png)
- [Poster teks padat — tes kedua](contoh-ocr/contoh-ocr-teks-padat.png)
- [Poster sengaja dibuat buram — tes kualitas gambar](contoh-ocr/contoh-ocr-kurang-jelas.png)

Poster contoh berisi data fiktif dan diberi label agar tidak disangka pengumuman sungguhan. Hasil yang diharapkan untuk poster jelas adalah sejumlah baris teks seperti judul, tanggal, waktu, lokasi, dan pemateri. Untuk gambar buram, hasil bisa tidak lengkap atau kosong; itu tes bahwa pengguna tetap perlu memeriksa hasil, bukan bukti semua tulisan pasti terbaca.

## Skenario tes manual

| Tes | Gambar/tindakan | Yang diamati |
| --- | --- | --- |
| OCR-01: gambar jelas | Pilih poster jelas dari galeri | Teks poster tampil; pilih baris judul dan periksa bahwa judul masuk ke kolom nama kegiatan. |
| OCR-02: tata letak berbeda | Pilih poster teks padat | Lihat apakah beberapa baris masih terbaca; koreksi sendiri jika ada karakter yang keliru. |
| OCR-03: gambar buram | Pilih poster buram | Teks bisa berkurang atau tidak terbaca. Aplikasi seharusnya menampilkan hasil kosong/pesan, bukan menyimpan hasil sebagai data benar tanpa pemeriksaan. |
| OCR-04: kamera | Tekan **Baca teks dari poster** → **Ambil foto** dan foto poster kertas dengan cahaya cukup | Izin kamera muncul bila diperlukan; hasil dibaca dan dapat diperiksa seperti dari galeri. |
| QR-01: kode QR saja | Belum dapat diuji sebagai fitur aplikasi | Aplikasi tidak mendekode QR. Hasil kosong untuk gambar QR saja adalah batas fitur saat ini. |

Catat hasil nyata di kolom hasil aktual pada lembar tes proyek. Akurasi dapat berubah menurut fokus kamera, cahaya, ukuran tulisan, kemiringan, kontras, dan jenis huruf. Gunakan teks Latin untuk alur yang sekarang tersedia.

## Bedanya dua REST API di aplikasi

**REST API** adalah cara aplikasi bertukar data lewat permintaan HTTP dan biasanya menerima JSON. REST API bukan nama database.

| Layanan | Siapa yang menyediakan | Untuk apa | Operasi/data |
| --- | --- | --- | --- |
| API jadwal salat AlAdhan | Layanan luar | Mengambil waktu salat sesuai kota/tanggal/metode yang dipilih | Aplikasi meminta jadwal (GET) lalu menyimpan cache lokal. API ini bukan tempat menyimpan agenda masjid. |
| REST API agenda proyek | Backend PHP proyek yang dijalankan lewat XAMPP | Mengelola kegiatan masjid | GET membaca daftar, POST menambah, PUT mengubah, DELETE menghapus. Datanya disimpan di MariaDB. |

Jadi keduanya sama-sama API bergaya REST, tetapi tugasnya berbeda: **AlAdhan memasok jadwal salat**, sedangkan **API PHP milik proyek mengelola agenda CRUD**. SQLite di perangkat menyimpan data lokal/cache; ibadah pribadi tetap lokal. Untuk membuat atau mengubah agenda masjid lewat API proyek, Apache/MySQL XAMPP dan alamat server yang benar harus aktif. Itu tidak diperlukan untuk sekadar mencoba OCR.

```text
AlAdhan -- jadwal salat --> aplikasi -- cache --> SQLite di HP

aplikasi -- GET/POST/PUT/DELETE agenda --> API PHP --> MariaDB (XAMPP)
```
