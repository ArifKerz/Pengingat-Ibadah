import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/app_controller.dart';
import '../../app/theme.dart';
import '../../core/widgets/common.dart';
import 'prayer_models.dart';

IconData prayerIcon(Prayer prayer) => switch (prayer) {
  Prayer.fajr => Icons.wb_twilight,
  Prayer.dhuhr => Icons.wb_sunny_outlined,
  Prayer.asr => Icons.light_mode_outlined,
  Prayer.maghrib => Icons.wb_twilight_outlined,
  Prayer.isha => Icons.nightlight_outlined,
};

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key, required this.controller});
  final AppController controller;
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  int selectedDay = 0;
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final now = c.city.now();
    return RefreshIndicator(
      onRefresh: () async {
        c.reloadPrayer(refresh: true);
        await c.prayerFuture;
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
        children: [
          PageIntro(
            'Waktu untuk mendekat',
            'Jadwal salat',
            'Jadwal berdasarkan pusat kota ${c.city.name}.',
            action: IconButton(
              tooltip: 'Perbarui jadwal',
              icon: const Icon(Icons.refresh),
              onPressed: () => c.reloadPrayer(refresh: true),
            ),
          ),
          SizedBox(
            height: 83,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 8,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final day = now.add(Duration(days: i));
                final selected = i == selectedDay;
                return Semantics(
                  selected: selected,
                  button: true,
                  label: DateFormat('EEEE d MMMM', 'id_ID').format(day),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => setState(() {
                      selectedDay = i;
                    }),
                    child: Container(
                      width: 60,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: selected
                            ? context.primary
                            : Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            i == 0
                                ? 'Hari ini'
                                : DateFormat('EEE', 'id_ID').format(day),
                            style: TextStyle(
                              fontSize: 10,
                              color: selected
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : context.muted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${day.day}',
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              color: selected
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 24),
          FutureBuilder<PrayerLoad>(
            future: c.prayerFuture,
            builder: (context, snapshot) {
              final result = snapshot.data ?? c.prayerData;
              final date = dateKey(now.add(Duration(days: selectedDay)));
              final matching = result.days.where(
                (d) => d.localDate == date && d.cityId == c.city.id,
              );
              final day = matching.isEmpty ? null : matching.first;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (snapshot.connectionState != ConnectionState.done) ...[
                    const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(
                      day == null
                          ? 'Memuat jadwal…'
                          : 'Memperbarui jadwal tersimpan…',
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (snapshot.hasError)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: InfoPanel('Jadwal belum dapat dimuat. Coba lagi.'),
                    ),
                  if (result.warning != null) ...[
                    InfoPanel(
                      result.warning!,
                      action: TextButton(
                        onPressed: () => c.reloadPrayer(refresh: true),
                        child: const Text('Coba lagi'),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (day == null &&
                      snapshot.connectionState == ConnectionState.done)
                    EmptyPanel(
                      title: 'Jadwal belum tersedia',
                      message: 'Hubungkan ke internet untuk mengambil jadwal tanggal ini. Jadwal hari lain tidak digunakan sebagai pengganti.',
                      icon: Icons.cloud_off_outlined,
                      action: FilledButton(
                        onPressed: () => c.reloadPrayer(refresh: true),
                        child: const Text('Muat jadwal'),
                      ),
                    ),
                  if (day != null) ...[
                    Card(
                      child: Column(
                        children: day.times
                            .map(
                              (time) => Column(
                                children: [
                                  if (kIsWeb)
                                    ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 6,
                                          ),
                                      leading: Icon(
                                        prayerIcon(time.prayer),
                                        color: context.primary,
                                      ),
                                      title: Text(
                                        time.prayer.label,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      subtitle: Text(
                                        '${clockLabel(time.at, c.city)} ${c.city.zoneLabel}',
                                        style: TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w700,
                                          color: context.primary,
                                        ),
                                      ),
                                    )
                                  else
                                    SwitchListTile.adaptive(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 6,
                                          ),
                                      secondary: Icon(
                                        prayerIcon(time.prayer),
                                        color: context.primary,
                                      ),
                                      title: Text(
                                        time.prayer.label,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      subtitle: Text(
                                        '${clockLabel(time.at, c.city)} ${c.city.zoneLabel}',
                                        style: TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w700,
                                          color: context.primary,
                                        ),
                                      ),
                                      value: c.settings.enabled(time.prayer),
                                      onChanged: (value) async {
                                        try {
                                          if (value && !c.access.allowed) {
                                            await c.notifications
                                                .requestPermission();
                                          }
                                          final enabled = {
                                            ...c.settings.prayerReminders,
                                          };
                                          value
                                              ? enabled.add(time.prayer.name)
                                              : enabled.remove(
                                                  time.prayer.name,
                                                );
                                          await c.saveSettings(
                                            c.settings.copyWith(
                                              prayerReminders: enabled,
                                            ),
                                          );
                                        } catch (_) {
                                          if (context.mounted) {
                                            showMessage(
                                              context,
                                              'Pengaturan pengingat belum tersimpan.',
                                            );
                                          }
                                        }
                                      },
                                    ),
                                  if (time.prayer != Prayer.isha)
                                    Divider(
                                      height: 1,
                                      indent: 18,
                                      endIndent: 18,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .outlineVariant
                                          .withValues(alpha: .5),
                                    ),
                                ],
                              ),
                            )
                            .toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Diperbarui ${DateFormat('d MMM, HH:mm', 'id_ID').format(c.city.now(day.fetchedAt))} ${c.city.zoneLabel}',
                      style: TextStyle(fontSize: 12, color: context.muted),
                    ),
                  ],
                  const SizedBox(height: 24),
                  InfoPanel(
                    'Sumber: AlAdhan · metode 20 (KEMENAG). Hasil dapat berbeda dengan jadwal masjid setempat. Periksa acuan masjid Anda.',
                  ),
                  const SizedBox(height: 12),
                  Text(
                    kIsWeb
                        ? 'Pengingat otomatis tersedia di aplikasi Android.'
                        : c.access.allowed
                        ? (c.access.exact
                              ? 'Pengingat tepat waktu diizinkan. Jeda: ${c.settings.offsetMinutes} menit.'
                              : 'Pengingat menggunakan mode perkiraan waktu dan dapat terlambat. Atur izin alarm di Pengaturan.')
                        : 'Notifikasi belum diizinkan. Jadwal tetap dapat dibaca; aktifkan izin di Pengaturan.',
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
