import '../../core/time/app_clock.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/app_controller.dart';
import '../../app/theme.dart';
import '../../core/widgets/common.dart';
import '../agenda/agenda_page.dart';
import 'prayer_models.dart';
import 'prayer_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    final now = c.city.now();
    final upcoming = c.activities
        .where((a) => !a.completed && a.startsAt.isAfter(AppClock.now()))
        .take(2)
        .toList();
    final todays = c.prayerData.days.where(
      (d) => d.localDate == dateKey(now) && d.cityId == c.city.id,
    );
    final times =
        c.prayerData.days
            .where((d) => d.cityId == c.city.id)
            .expand((d) => d.times)
            .where((t) => t.at.isAfter(AppClock.now()))
            .toList()
          ..sort((a, b) => a.at.compareTo(b.at));
    final next = times.isEmpty ? null : times.first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: context.primary.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.mosque_outlined,
                color: context.primary,
                size: 23,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'RUANG IBADAH',
                    style: TextStyle(
                      color: context.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Text(
                    c.city.name,
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => c.navigate(3),
              tooltip: 'Pengaturan',
              icon: const Icon(Icons.tune),
            ),
          ],
        ),
        const SizedBox(height: 30),
        Text(
          'Assalamu’alaikum.',
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        const SizedBox(height: 8),
        Text(
          'Jaga waktu, hadirkan kebaikan.',
          style: TextStyle(color: context.muted),
        ),
        const SizedBox(height: 24),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: forest,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.network(
                  'https://images.unsplash.com/photo-1767555678276-66db92f03075?auto=format&fit=crop&fm=jpg&ixlib=rb-4.1.0&q=78&w=1200',
                  fit: BoxFit.cover,
                  alignment: const Alignment(0.65, 0),
                  errorBuilder: (context, error, stackTrace) => const SizedBox.expand(),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [forest.withValues(alpha: .88), const Color(0xFF0B211A).withValues(alpha: .91)],
                    ),
                  ),
                ),
              ),
              const Positioned(
                right: -28,
                bottom: -10,
                width: 185,
                height: 220,
                child: Opacity(opacity: .32, child: ExcludeSemantics(child: MosqueArt())),
              ),
              Padding(
                padding: const EdgeInsets.all(26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next == null ? 'JADWAL SALAT' : 'SALAT BERIKUTNYA',
                      style: const TextStyle(
                        color: Color(0xFFC5D9BE),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      next?.prayer.label ?? 'Siapkan hari Anda',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 31,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    if (next != null) ...[
                      Text(
                        '${clockLabel(next.at, c.city)} ${c.city.zoneLabel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 38,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      PrayerCountdown(
                        target: next.at,
                        onReached: () => c.resume(),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Ambil jadwal salat untuk wilayah Anda.',
                        style: TextStyle(
                          color: Color(0xFFE1EBDD),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () {
                          c.navigate(1);
                          c.reloadPrayer();
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.zero,
                        ),
                        child: const Text('Lihat jadwal →'),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 26),
        SectionTitle(
          'Hari ini',
          action: TextButton(
            onPressed: () => c.navigate(1),
            child: const Text('Jadwal lengkap'),
          ),
        ),
        Text(
          DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(now),
          style: TextStyle(color: context.muted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        if (todays.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: todays.first.times
                    .map(
                      (t) => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              prayerIcon(t.prayer),
                              size: 21,
                              color: context.primary,
                            ),
                            const SizedBox(width: 14),
                            Expanded(child: Text(t.prayer.label)),
                            Text(
                              clockLabel(t.at, c.city),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Tooltip(
                              message: c.settings.enabled(t.prayer)
                                  ? 'Pengingat dipilih'
                                  : 'Pengingat mati',
                              child: Icon(
                                c.settings.enabled(t.prayer)
                                    ? Icons.notifications_active_outlined
                                    : Icons.notifications_off_outlined,
                                size: 17,
                                color: context.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
        if (todays.isEmpty)
          FutureBuilder<PrayerLoad>(
            future: c.prayerFuture,
            builder: (context, snapshot) =>
                snapshot.connectionState != ConnectionState.done
                ? const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 14),
                          Expanded(child: Text('Mengambil jadwal salat…')),
                        ],
                      ),
                    ),
                  )
                : EmptyPanel(
                    title: 'Jadwal belum tersedia',
                    message: c.prayerData.warning ?? 'Hubungkan ke internet untuk mengambil jadwal hari ini.',
                    icon: Icons.cloud_off_outlined,
                    action: TextButton(
                      onPressed: () => c.reloadPrayer(refresh: true),
                      child: const Text('Coba lagi'),
                    ),
                  ),
          ),
        const SizedBox(height: 26),
        SectionTitle(
          'Agenda mendatang',
          action: TextButton(
            onPressed: () => c.navigate(2),
            child: const Text('Lihat semua'),
          ),
        ),
        if (upcoming.isEmpty)
          EmptyPanel(
            title: 'Ada rencana kebaikan?',
            message: 'Simpan kegiatan masjid atau ibadah pribadi yang ingin Anda luangkan waktunya.',
            action: TextButton(
              onPressed: () => addActivity(c),
              child: const Text('+ Tambah kegiatan'),
            ),
          ),
        ...upcoming.map(
          (a) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ActivityCard(
              value: a,
              onTap: () => openActivity(context, c, a),
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (!kIsWeb)
          InkWell(
            onTap: () => addActivity(c, scan: true),
            borderRadius: BorderRadius.circular(18),
            child: Ink(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: context.primary.withValues(alpha: .065),
              ),
              child: Row(
                children: [
                  Icon(Icons.document_scanner_outlined, color: context.primary),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dari poster ke agenda',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'Baca teks, periksa, lalu simpan.',
                          style: TextStyle(fontSize: 12, color: context.muted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward, size: 19),
                ],
              ),
            ),
          ),
        if (c.systemWarning != null)
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: InfoPanel(c.systemWarning!),
          ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            'Satu langkah kecil, setiap hari.',
            style: TextStyle(
              color: context.muted,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      ],
    );
  }
}

class PrayerCountdown extends StatefulWidget {
  const PrayerCountdown({
    super.key,
    required this.target,
    required this.onReached,
  });
  final DateTime target;
  final VoidCallback onReached;
  @override
  State<PrayerCountdown> createState() => _PrayerCountdownState();
}

class _PrayerCountdownState extends State<PrayerCountdown> {
  Timer? timer;
  bool reached = false;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (widget.target.isBefore(AppClock.now()) && !reached) {
        reached = true;
        widget.onReached();
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant PrayerCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target) reached = false;
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.target.difference(AppClock.now());
    final seconds = left.inSeconds.clamp(0, 864000);
    final hours = seconds ~/ 3600, minutes = (seconds % 3600) ~/ 60;
    return Text(
      'Dalam $hours jam $minutes menit ${seconds % 60} detik',
      style: const TextStyle(color: Color(0xFFE0EBDD), fontSize: 12),
    );
  }
}
