# ADR-016: Menampilkan aplikasi sebelum pekerjaan latar belakang

- Status: Diterapkan, perlu diverifikasi di perangkat fisik
- Tanggal: 17 Desember 2026

## Konteks

Pembukaan aplikasi menunggu rekonsiliasi pengingat, pemeriksaan REST API agenda, dan pendaftaran WorkManager sebelum `runApp`. Pada HP dengan jaringan lambat atau proses Android lebih terbatas, pekerjaan itu menunda layar pertama meskipun tampilan utama dapat dibangun dari pengaturan dan cache SQLite lokal.

## Keputusan

1. Inisialisasi minimum yang diperlukan untuk membangun controller tetap dilakukan sebelum layar pertama: database lokal, plugin notifikasi, pengaturan, agenda tersimpan, dan status izin.
2. Tampilkan aplikasi setelah data lokal siap. Jalankan rekonsiliasi jadwal notifikasi, pembaruan REST API agenda, pemuatan jadwal salat, dan pendaftaran WorkManager sesudahnya secara asinkron.
3. Bila pekerjaan latar belakang gagal, pertahankan aplikasi tetap terbuka dan tampilkan status/kesalahan lewat controller. Pengguna dapat mencoba rekonsiliasi ulang dari Pengaturan.
4. Pengujian suara satu menit memakai notifikasi Android yang dijadwalkan, dengan kanal sesuai pilihan demo. Ini membuktikan alur penjadwalan notifikasi lebih dekat ke penggunaan nyata daripada pemutar audio langsung.

## Dampak dan batasan

- Layar pertama dapat tampil dengan data agenda tersimpan sebelum server memberikan pembaruan. Indikator status server tetap menjelaskan apakah sinkronisasi berhasil.
- Penjadwalan awal mungkin selesai setelah layar pertama tampil; status izin dan jumlah pengingat dapat diperbarui sesudahnya.
- Demo satu menit mengikuti izin alarm tepat waktu, izin notifikasi, kanal suara, mode senyap, Jangan Ganggu, dan kebijakan baterai perangkat. Mode perkiraan dapat terlambat.
- Pengurangan jeda sebelum frame pertama perlu diukur di perangkat Android. Cold start tetap melibatkan startup Flutter dan inisialisasi platform.

## Verifikasi

- Jalankan `flutter analyze`, tes planner/notifikasi, dan build Android.
- Buka APK pada Oppo Reno 3, catat waktu cold start dan pembukaan berikutnya.
- Pilih suara demo lalu jadwalkan uji satu menit; pastikan notifikasi berbunyi melalui kanal yang dipilih.
- Uji server API tersedia dan tidak tersedia untuk memastikan UI tetap terbuka.
