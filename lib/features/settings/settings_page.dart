import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../app/app_controller.dart';
import '../../app/theme.dart';
import '../../core/notifications/android_audio_demo.dart';
import '../../core/widgets/common.dart';
import '../prayer/prayer_models.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.controller});
  final AppController controller;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool busy = false;
  AlarmDemoSound selectedDemoSound = AlarmDemoSound.fajr;
  Future<void> perform(
    Future<void> Function() action, {
    String? success,
  }) async {
    if (busy) return;
    setState(() {
      busy = true;
    });
    try {
      await action();
      if (mounted && success != null) showMessage(context, success);
    } catch (error) {
      if (mounted) {
        final detail = error is PlatformException
            ? error.message
            : error is StateError || error is UnsupportedError
            ? error.toString().replaceFirst('Bad state: ', '')
            : null;
        showMessage(
          context,
          detail?.isNotEmpty == true
              ? detail!
              : 'Perubahan belum dapat diterapkan. Coba lagi.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
      children: [
        const PageIntro(
          'Sesuai keseharian Anda',
          'Pengaturan',
          'Atur wilayah, pengingat, dan kenyamanan membaca.',
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.only(bottom: 18),
            child: LinearProgressIndicator(),
          ),
        const SectionTitle('Wilayah jadwal'),
        DropdownButtonFormField<String>(
          key: ValueKey(c.settings.cityId),
          initialValue: c.settings.cityId,
          decoration: const InputDecoration(labelText: 'Pusat kota'),
          items: City.supported
              .map(
                (city) => DropdownMenuItem(
                  value: city.id,
                  child: Text('${city.name} · ${city.zoneLabel}'),
                ),
              )
              .toList(),
          onChanged: busy
              ? null
              : (id) => perform(
                  () => c.saveSettings(
                    c.settings.copyWith(cityId: id),
                    fetch: true,
                  ),
                ),
        ),
        const SizedBox(height: 12),
        Text(
          'Jadwal memakai koordinat pusat kota, bukan GPS perangkat. Kegiatan yang Anda simpan tetap mengikuti zona waktu kegiatannya.',
          style: TextStyle(color: context.muted, fontSize: 12),
        ),
        if (kIsWeb) ...[
          const SizedBox(height: 28),
          const SectionTitle('Fitur web'),
          const InfoPanel(
            'Jadwal dan agenda tersimpan di browser ini. Pengingat otomatis dan pemindaian poster tersedia di aplikasi Android.',
          ),
        ] else ...[
          const SizedBox(height: 28),
          const SectionTitle('Pengingat salat'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    c.access.allowed
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_off_outlined,
                    color: context.primary,
                  ),
                  title: const Text('Izin notifikasi'),
                  subtitle: Text(
                    c.access.allowed ? 'Diizinkan' : 'Belum diizinkan',
                  ),
                  trailing: TextButton(
                    onPressed: busy
                        ? null
                        : () => perform(() async {
                            await c.notifications.requestPermission();
                            await c.reschedule();
                          }),
                    child: const Text('Atur'),
                  ),
                ),
                const Divider(height: 1, indent: 18, endIndent: 18),
                ListTile(
                  leading: Icon(Icons.alarm_outlined, color: context.primary),
                  title: const Text('Ketepatan pengingat'),
                  subtitle: Text(
                    c.access.exact
                        ? 'Alarm tepat waktu diizinkan'
                        : 'Mode perkiraan waktu',
                  ),
                  trailing: TextButton(
                    onPressed: busy
                        ? null
                        : () => perform(() async {
                            await c.notifications.requestExact();
                            await c.reschedule();
                          }),
                    child: const Text('Atur'),
                  ),
                ),
                const Divider(height: 1, indent: 18, endIndent: 18),
                ListTile(
                  leading: Icon(
                    Icons.event_available_outlined,
                    color: context.primary,
                  ),
                  title: Text('${c.scheduledCount} pengingat terdaftar'),
                  subtitle: Text(
                    c.failedCount > 0
                        ? '${c.failedCount} pengingat perlu diperiksa'
                        : 'Untuk 7 hari ke depan',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!c.access.exact)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: InfoPanel(
                'Tanpa izin alarm tepat waktu, Android dapat menunda pengingat. HP mati, force-stop, atau pembatasan baterai juga dapat menghambat notifikasi.',
              ),
            ),
          const SizedBox(height: 8),
          const SectionTitle('Suara pengingat salat'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Subuh memakai rekaman Abdul Basit. Zuhur, Asar, Magrib, dan Isya memakai rekaman Assem Bukhrare.',
                    style: TextStyle(height: 1.45),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    key: ValueKey(c.settings.offsetMinutes),
                    initialValue: c.settings.offsetMinutes,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Waktu bunyi sebelum salat',
                    ),
                    items: [0, 1, 5, 10, 15, 30]
                        .map(
                          (minutes) => DropdownMenuItem(
                            value: minutes,
                            child: Text(
                              minutes == 0
                                  ? 'Tepat saat masuk waktu salat'
                                  : '$minutes menit sebelum waktu salat',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: busy
                        ? null
                        : (minutes) => perform(
                            () => c.saveSettings(
                              c.settings.copyWith(offsetMinutes: minutes),
                            ),
                          ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<AlarmDemoSound>(
                    key: ValueKey(selectedDemoSound),
                    initialValue: selectedDemoSound,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Pilih suara untuk demo',
                    ),
                    items: AlarmDemoSound.values
                        .map(
                          (sound) => DropdownMenuItem(
                            value: sound,
                            child: Text(
                              sound.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: busy
                        ? null
                        : (sound) {
                            if (sound != null) {
                              setState(() => selectedDemoSound = sound);
                            }
                          },
                  ),
                  const SizedBox(height: 10),
                  FilledButton.tonalIcon(
                    onPressed: busy
                        ? null
                        : () => perform(
                            () => c.audioDemo.play(selectedDemoSound),
                            success: 'Demo diputar. Volume mengikuti pengaturan alarm HP.',
                          ),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Putar audio pratinjau'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => perform(c.audioDemo.stop),
                    icon: const Icon(Icons.stop),
                    label: const Text('Hentikan audio pratinjau'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => perform(
                            () => c.notifications.testScheduledSound(
                              selectedDemoSound,
                            ),
                            success: 'Demo dijadwalkan sekitar 1 menit lagi. Jika alarm tepat waktu tidak diizinkan, Android mungkin sedikit menundanya.',
                          ),
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('Uji pengingat berbunyi 1 menit lagi'),
                  ),
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => perform(
                            () => c.audioDemo.openNotificationSettings(
                              selectedDemoSound.channelId,
                            ),
                          ),
                    icon: const Icon(Icons.tune),
                    label: const Text('Atur suara kanal di HP'),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pratinjau diputar langsung. Tombol uji menjadwalkan notifikasi nyata sekitar 1 menit ke depan dengan suara pilihan; ketepatannya mengikuti izin alarm, mode senyap, Jangan Ganggu, dan kanal notifikasi HP.',
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const SectionTitle('Pengingat ulang kegiatan'),
          DropdownButtonFormField<int>(
            key: ValueKey(c.settings.activityRepeatMinutes),
            initialValue: c.settings.activityRepeatMinutes,
            decoration: const InputDecoration(
              labelText: 'Jika pengingat kegiatan belum dibuka',
            ),
            items: const [
              DropdownMenuItem(value: 0, child: Text('Tidak diulang')),
              DropdownMenuItem(value: 1, child: Text('Setiap 1 menit')),
              DropdownMenuItem(value: 5, child: Text('Setiap 5 menit')),
            ],
            onChanged: busy
                ? null
                : (minutes) => perform(
                    () => c.saveSettings(
                      c.settings.copyWith(activityRepeatMinutes: minutes),
                    ),
                  ),
          ),
          const SizedBox(height: 8),
          Text(
            'Pengingat akan diulang paling banyak 5 kali. Membuka salah satu notifikasi kegiatan menghentikan pengulangan berikutnya.',
            style: TextStyle(color: context.muted, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy
                ? null
                : () => perform(
                    c.reschedule,
                    success: c.systemWarning == null
                        ? 'Pemeriksaan penjadwalan selesai.'
                        : null,
                  ),
            icon: const Icon(Icons.refresh),
            label: const Text('Periksa penjadwalan ulang'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: busy ? null : () => perform(c.reopenSetup),
            icon: const Icon(Icons.assistant_outlined),
            label: const Text('Buka panduan pengaturan awal'),
          ),
          if (c.systemWarning != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: InfoPanel(c.systemWarning!),
            ),
          const SizedBox(height: 28),
          const SectionTitle('Pembaruan data'),
          const Text(
            'Jadwal disimpan di HP setelah berhasil diambil. Pembaruan latar belakang dicoba setiap 12 jam dan dapat ditunda Android.',
          ),
          const SizedBox(height: 10),
          Text(
            c.lastBackground == null
                ? 'Belum ada pembaruan latar belakang yang tercatat.'
                : 'Pembaruan latar belakang terakhir: ${DateFormat('d MMM yyyy HH:mm', 'id_ID').format(c.city.now(DateTime.parse(c.lastBackground!)))} ${c.city.zoneLabel}',
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
          if (c.backgroundError?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: InfoPanel(c.backgroundError!),
            ),
        ],
        const SizedBox(height: 28),
        const SectionTitle('Tampilan'),
        Card(
          child: SwitchListTile.adaptive(
            secondary: Icon(Icons.dark_mode_outlined, color: context.primary),
            title: const Text('Mode gelap'),
            value: c.themeMode == ThemeMode.dark,
            onChanged: busy ? null : (v) => perform(() => c.setDark(v)),
          ),
        ),
        const SizedBox(height: 28),
        const SectionTitle('Tentang aplikasi'),
        const Text(
          'Pengingat Jadwal Ibadah dan Kegiatan Masjid',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        const Text(
          kIsWeb
              ? 'Versi web · data di browser ini.\nJadwal salat: AlAdhan, metode 20 (KEMENAG).\nAlarm dan OCR tersedia di aplikasi Android.'
              : 'Versi pribadi · data di perangkat ini.\nJadwal salat: AlAdhan, metode 20 (KEMENAG).\nPembacaan poster: ML Kit Text Recognition.\nFoto beranda: Enes Doğan melalui Unsplash, Unsplash License.',
        ),
        const SizedBox(height: 14),
        const InfoPanel(
          kIsWeb
              ? 'Cocokkan jadwal dengan acuan masjid setempat. AlAdhan bukan API resmi pemerintah. Menghapus data situs atau memakai mode privat dapat menghilangkan agenda di browser.'
              : 'Cocokkan jadwal dengan acuan masjid setempat. Metode bernama KEMENAG pada AlAdhan bukan berarti layanan ini API resmi pemerintah. Data lokal dapat hilang jika aplikasi dihapus atau data aplikasi dibersihkan.',
        ),
        const SizedBox(height: 16),
        Text(
          'Dibuat untuk membantu Anda mengatur waktu ibadah dan kegiatan.',
          style: TextStyle(fontSize: 12, color: context.muted),
        ),
      ],
    );
  }
}
