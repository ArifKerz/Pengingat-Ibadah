# ADR-015: Suara pengingat salat, demo audio, dan pengulangan agenda

- Status: Diterapkan untuk aplikasi Android; verifikasi akhir di HP masih diperlukan
- Tanggal: 17 Desember 2026

## Konteks

Pengingat sebelumnya hanya membuat notifikasi dengan kanal umum `ibadah_reminders_v1`. Kode belum mengaitkan rekaman adzan khusus ke salat tertentu, belum menyediakan pemutar demo, dan belum mengulang pengingat agenda. Android menyimpan bunyi dan perilaku di kanal notifikasi; setelah kanal dibuat, aplikasi tidak dapat mengganti perilaku kanal itu secara diam-diam.

## Keputusan

1. Bundel dua berkas audio yang diberikan pemilik proyek ke `android/app/src/main/res/raw/` dengan nama `adhan_fajr.mp3` (Abdul Basit, khusus Subuh) dan `adhan_other.mp3` (Assem Bukhrare, Zuhur, Asar, Magrib, dan Isya).
2. Buat kanal Android terpisah untuk adzan Subuh, adzan salat lain, alarm bawaan HP, dan pengingat kegiatan. Kanal baru memakai akhiran versi `v2`, supaya perangkat yang pernah membuat kanal lama memperoleh perilaku kanal yang baru ketika alarm direkonsiliasi.
3. Jika panggilan penjadwalan kanal adzan mengembalikan error, coba jadwalkan ulang notifikasi melalui kanal alarm bawaan HP. Pratinjau audio memutar rekaman penuh memakai audio stream alarm; jika resource tidak ditemukan, pratinjau beralih ke ringtone alarm bawaan. Android tidak memberi aplikasi jaminan untuk mendeteksi semua kondisi saat suara kanal dibisukan atau dicegah oleh pengaturan perangkat.
4. Halaman Pengaturan menyediakan pilihan suara demo, tombol putar/hentikan pratinjau, demo notifikasi terjadwal satu menit ke depan dengan suara yang dipilih, dan pintasan ke pengaturan kanal Android. Demo terjadwal menggunakan notifikasi Android sungguhan, bukan hanya pemutar audio di aplikasi.
5. Fitur text-to-speech untuk nama kegiatan dihapus. Notifikasi agenda tetap menampilkan nama kegiatan sebagai teks.
6. Pengulangan agenda dapat dimatikan atau dijadwalkan setiap 1/5 menit. Pengulangan dibatasi lima kali per kegiatan. Membuka salah satu notifikasi agenda membatalkan pengulangan tersisa; menggeser notifikasi tanpa membukanya tidak dianggap sebagai konfirmasi.
7. Pengguna dapat memilih notifikasi salat tepat saat masuk waktu atau 1/5/10/15/30 menit sebelumnya. Bawaan aplikasi tetap lima menit sebelumnya. Bunyi adzan memakai rekaman yang dipetakan ke salat: Abdul Basit untuk Subuh, Assem Bukhrare untuk salat lain.

## Dampak dan batasan

- Pengaturan suara kanal dapat diubah pengguna di Pengaturan Android → Aplikasi → Pengingat Ibadah → Notifikasi. Mode senyap, volume alarm/notifikasi, Jangan Ganggu, izin notifikasi/alarm, dan pembatasan baterai tetap dapat menahan atau mematikan suara; aplikasi tidak boleh mengambil alih pilihan sistem tersebut.
- Kanal lama tetap tercatat di Android, tetapi pengingat berikutnya memakai kanal versi baru. Jika kanal baru sudah dibuat lalu dimatikan pengguna, aplikasi tidak menyalakannya kembali secara paksa.
- File rekaman disediakan pengguna. Lisensi atau hak distribusinya tidak dinyatakan di dalam berkas; periksa izin penggunaan sebelum mendistribusikan APK ke publik.
- Implementasi harus diuji di perangkat Android sungguhan untuk memastikan volume, durasi bunyi notifikasi, izin khusus tiap merek, dan notifikasi demo terjadwal.

## Verifikasi yang direncanakan

- Jalankan pengujian unit untuk pemetaan Subuh vs salat lain, pengulangan interval, dan pembatalan pengulangan saat notifikasi dibuka.
- Di HP, putar pratinjau audio, uji notifikasi terjadwal satu menit untuk tiap pilihan, lalu jadwalkan satu pengingat salat dan satu kegiatan dalam waktu dekat.
- Matikan izin notifikasi/alarm satu per satu untuk memastikan pesan status dan jalur fallback tidak menyatakan alarm aktif secara keliru.

## Referensi teknis

- [flutter_local_notifications 19.5.0: suara kustom Android dan kanal notifikasi](https://pub.dev/packages/flutter_local_notifications/versions/19.5.0)
- [Android Developers: kanal notifikasi dan perilaku suara](https://developer.android.com/develop/ui/compose/notifications/channels)
- [Android Developers: aturan memulai foreground service dari latar belakang](https://developer.android.com/develop/background-work/services/fgs/restrictions-bg-start)
