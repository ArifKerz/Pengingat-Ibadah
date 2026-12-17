import '../../core/time/app_clock.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../app/app_controller.dart';
import '../../app/theme.dart';
import '../../core/widgets/common.dart';
import 'activity.dart';
import 'activity_form.dart';

String activityWhen(Activity value) => DateFormat(
  'd MMM yyyy · HH:mm',
  'id_ID',
).format(tz.TZDateTime.from(value.startsAt, tz.getLocation(value.zone)));
String zoneLabel(String zone) => switch (zone) {
  'Asia/Jakarta' => 'WIB',
  'Asia/Jayapura' => 'WIT',
  _ => 'WITA',
};

Future<void> openActivity(
  BuildContext context,
  AppController c,
  Activity value,
) async {
  await Get.to<void>(
    () => ActivityDetail(controller: c, activityId: value.id!),
  );
}

Future<void> addActivity(AppController c, {bool scan = false}) async {
  await Get.to<bool>(() => ActivityForm(controller: c, scan: scan));
}

class ActivityCard extends StatelessWidget {
  const ActivityCard({super.key, required this.value, required this.onTap});
  final Activity value;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 52,
              decoration: BoxDecoration(
                color: context.primary.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                value.category == 'Ibadah pribadi'
                    ? Icons.auto_stories_outlined
                    : Icons.mosque_outlined,
                color: context.primary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${value.category.toUpperCase()} · ${value.serverId == null ? 'HP' : 'SERVER'}',
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                      color: context.primary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${activityWhen(value)} ${zoneLabel(value.zone)}',
                    style: TextStyle(fontSize: 12, color: context.muted),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value.place,
                    style: TextStyle(fontSize: 12, color: context.muted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (value.completed)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('✓ Selesai', style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: context.muted, size: 18),
          ],
        ),
      ),
    ),
  );
}

class AgendaPage extends StatefulWidget {
  const AgendaPage({super.key, required this.controller});
  final AppController controller;
  @override
  State<AgendaPage> createState() => _AgendaPageState();
}

class _AgendaPageState extends State<AgendaPage> {
  String filter = 'Semua';
  DateTime? selectedDate;
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final entries = c.activities.where((a) {
      if (filter != 'Semua' && a.category != filter) return false;
      if (selectedDate != null) {
        final local = tz.TZDateTime.from(a.startsAt, tz.getLocation(a.zone));
        if (local.year != selectedDate!.year ||
            local.month != selectedDate!.month ||
            local.day != selectedDate!.day) {
          return false;
        }
      }
      return true;
    }).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 110),
      children: [
        const PageIntro(
          'Rencana kebaikan',
          'Agenda Anda',
          'Satu tempat untuk ibadah pribadi dan kegiatan masjid.',
        ),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => addActivity(c),
                icon: const Icon(Icons.add),
                label: const Text('Tambah kegiatan'),
              ),
            ),
            if (!kIsWeb) const SizedBox(width: 10),
            if (!kIsWeb)
              IconButton.filledTonal(
                onPressed: () => addActivity(c, scan: true),
                tooltip: 'Pindai poster',
                icon: const Icon(Icons.document_scanner_outlined),
              ),
          ],
        ),
        if (c.activityApi != null) ...[
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: Icon(
                c.activityApiAvailable
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_off_outlined,
                color: c.activityApiAvailable
                    ? context.primary
                    : context.muted,
              ),
              title: Text(
                c.activityApiAvailable
                    ? 'API agenda tersambung'
                    : 'API agenda belum tersambung',
              ),
              subtitle: Text(
                c.activityApiAvailable
                    ? 'Agenda masjid disimpan di server. Ibadah pribadi dan label HP tetap di perangkat ini.'
                    : c.activityApiError ??
                        'Kegiatan baru akan disimpan di HP. Kegiatan server perlu koneksi untuk diubah.',
              ),
              trailing: IconButton(
                tooltip: 'Coba sambungkan kembali',
                onPressed: c.refreshActivityServer,
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: ['Semua', ...activityCategories]
                .map(
                  (v) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(v),
                      selected: filter == v,
                      onSelected: (_) => setState(() {
                        filter = v;
                      }),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text(
                selectedDate == null
                    ? 'Semua tanggal'
                    : DateFormat('d MMMM yyyy', 'id_ID').format(selectedDate!),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (selectedDate != null)
              IconButton(
                tooltip: 'Hapus filter tanggal',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() {
                  selectedDate = null;
                }),
              ),
            IconButton(
              tooltip: 'Pilih tanggal',
              icon: const Icon(Icons.calendar_month_outlined),
              onPressed: () async {
                final now = AppClock.now();
                final date = await showDatePicker(
                  context: context,
                  initialDate: selectedDate ?? now,
                  firstDate: DateTime(now.year - 5),
                  lastDate: DateTime(now.year + 5),
                );
                if (date != null && mounted) {
                  setState(() {
                    selectedDate = date;
                  });
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (entries.isEmpty)
          EmptyPanel(
            title: c.activities.isEmpty
                ? 'Mulai dari satu kegiatan'
                : 'Belum ada kegiatan yang sesuai',
            message: c.activities.isEmpty
                ? 'Tambahkan kajian, membaca Al-Quran, atau kegiatan masjid yang ingin Anda ikuti.'
                : 'Coba kategori atau tanggal lainnya.',
            action: TextButton(
              onPressed: () => addActivity(c),
              child: const Text('Buat kegiatan pertama'),
            ),
          ),
        ...entries.map(
          (a) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ActivityCard(
              value: a,
              onTap: () => openActivity(context, c, a),
            ),
          ),
        ),
      ],
    );
  }
}

class ActivityDetail extends StatelessWidget {
  const ActivityDetail({
    super.key,
    required this.controller,
    required this.activityId,
  });
  final AppController controller;
  final int activityId;

  @override
  Widget build(BuildContext context) => GetBuilder<AppController>(
    builder: (c) {
      final found = c.activities.where((a) => a.id == activityId);
      if (found.isEmpty) {
        return Scaffold(
          appBar: AppBar(title: const Text('Detail kegiatan')),
          body: const Padding(
            padding: EdgeInsets.all(24),
            child: EmptyPanel(
              title: 'Kegiatan tidak tersedia',
              message: 'Kegiatan ini sudah dihapus dari perangkat.',
            ),
          ),
        );
      }
      final a = found.first;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Detail kegiatan'),
          actions: [
            IconButton(
              tooltip: 'Ubah kegiatan',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () =>
                  Get.to<bool>(() => ActivityForm(controller: c, initial: a)),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            PageIntro(
              a.category,
              a.title,
              '${activityWhen(a)} ${zoneLabel(a.zone)}',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.place_outlined, color: context.primary),
                        const SizedBox(width: 10),
                        Expanded(child: Text(a.place)),
                      ],
                    ),
                    const Divider(),
                    Text(
                      a.reminder
                          ? 'Pengingat: ${a.offsetMinutes == 0 ? 'saat dimulai' : '${a.offsetMinutes} menit sebelumnya'}'
                          : 'Pengingat dimatikan',
                    ),
                    if (a.notes.isNotEmpty) ...[
                      const Divider(),
                      SelectableText(a.notes),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () async {
                try {
                  await c.saveActivity(a.withCompleted(!a.completed));
                  if (context.mounted) {
                    showMessage(
                      context,
                      a.completed
                          ? 'Kegiatan diaktifkan kembali.'
                          : 'Kegiatan ditandai selesai.',
                    );
                  }
                } catch (_) {
                  if (context.mounted) {
                    showMessage(
                      context,
                      'Status belum dapat diubah. Coba lagi.',
                    );
                  }
                }
              },
              icon: Icon(a.completed ? Icons.undo : Icons.check),
              label: Text(a.completed ? 'Aktifkan kembali' : 'Tandai selesai'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Hapus kegiatan?'),
                    content: const Text(
                      'Kegiatan akan dihapus dan pengingatnya dibatalkan.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Kembali'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                try {
                  await c.deleteActivity(activityId);
                  Get.back<void>();
                } catch (_) {
                  if (context.mounted) {
                    showMessage(
                      context,
                      'Kegiatan belum dapat dihapus. Coba lagi.',
                    );
                  }
                }
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus kegiatan'),
            ),
            const SizedBox(height: 20),
            InfoPanel(
              a.serverId == null
                  ? 'Data kegiatan dan status selesai ini hanya tersimpan di HP ini.'
                  : 'Data kegiatan ini tersimpan pada API agenda dan juga di-cache pada HP untuk membantu pengingat.',
            ),
          ],
        ),
      );
    },
  );
}
