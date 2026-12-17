import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

import '../core/widgets/common.dart';
import '../features/agenda/agenda_page.dart';
import '../features/prayer/home_page.dart';
import '../features/prayer/prayer_models.dart';
import '../features/prayer/prayer_page.dart';
import '../features/settings/settings_page.dart';
import 'app_controller.dart';
import 'theme.dart';

class IbadahApp extends StatefulWidget {
  const IbadahApp({super.key, required this.controller});
  final AppController controller;
  @override
  State<IbadahApp> createState() => _IbadahAppState();
}

class _IbadahAppState extends State<IbadahApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.notifications.onTap = handlePayload;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final payload = widget.controller.notifications.launchPayload;
      if (payload != null) handlePayload(payload);
    });
  }

  void handlePayload(String payload) {
    final c = widget.controller;
    if (payload.startsWith('activity:')) {
      final id = int.tryParse(payload.substring(9));
      if (id != null) {
        unawaited(c.acknowledgeActivityReminders(id).catchError((Object _) {}));
        c.navigate(2);
        Get.to<void>(() => ActivityDetail(controller: c, activityId: id));
      }
    } else {
      c.navigate(1);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.controller.settings.onboarded) {
      widget.controller.resume().catchError((Object _) {
        widget.controller.systemWarning =
            'Pembaruan belum selesai. Coba lagi di Pengaturan.';
        widget.controller.update();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.notifications.onTap = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GetBuilder<AppController>(
    init: widget.controller,
    autoRemove: false,
    builder: (c) => GetMaterialApp(
      title: 'Pengingat Ibadah',
      debugShowCheckedModeBanner: false,
      theme: ibadahTheme(Brightness.light),
      darkTheme: ibadahTheme(Brightness.dark),
      themeMode: c.themeMode,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: c.settings.onboarded
          ? (c.setupCompleted
                ? _Shell(controller: c)
                : NotificationSetup(controller: c))
          : Onboarding(controller: c),
    ),
  );
}

class NotificationSetup extends StatefulWidget {
  const NotificationSetup({super.key, required this.controller});
  final AppController controller;

  @override
  State<NotificationSetup> createState() => _NotificationSetupState();
}

class _NotificationSetupState extends State<NotificationSetup> {
  bool busy = false;
  bool enablePrayerReminders = true;

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      await widget.controller.reschedule();
      if (!widget.controller.access.allowed && mounted) {
        showMessage(
          context,
          'Jika dialog tidak muncul, buka Setelan HP → Aplikasi → Ruang Ibadah → Notifikasi.',
        );
      }
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Pengaturan belum dapat dibuka. Anda bisa mencobanya lagi dari menu Pengaturan.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> finish() async {
    final c = widget.controller;
    if (enablePrayerReminders && c.settings.prayerReminders.isEmpty) {
      await c.saveSettings(
        c.settings.copyWith(
          prayerReminders: Prayer.values.map((prayer) => prayer.name).toSet(),
        ),
      );
    } else if (!enablePrayerReminders &&
        c.settings.prayerReminders.isNotEmpty) {
      await c.saveSettings(c.settings.copyWith(prayerReminders: {}));
    }
    await c.completeSetup();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final text = Theme.of(context).colorScheme.onSurface;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
              children: [
                Row(
                  children: [
                    const Icon(Icons.mosque_outlined, size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'RUANG IBADAH',
                      style: TextStyle(
                        color: context.primary,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Container(
                  height: 148,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF174E42), Color(0xFF0B2D23)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: 16,
                        bottom: -10,
                        width: 125,
                        height: 145,
                        child: ExcludeSemantics(
                          child: MosqueArt(color: const Color(0xFF83BE83)),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Text(
                              'LANGKAH TERAKHIR',
                              style: TextStyle(
                                color: Color(0xFFC5D9BE),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.8,
                              ),
                            ),
                            SizedBox(height: 8),
                            SizedBox(
                              width: 265,
                              child: Text(
                                'Mari siapkan pengingat ibadah',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  height: 1.15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Mari saya pandu mengaktifkan pengingat terlebih dahulu, agar ikhtiar menjaga waktu salat tetap terarah dan tidak tersesat di menu pengaturan.',
                  style: TextStyle(color: text, fontSize: 15, height: 1.5),
                ),
                const SizedBox(height: 7),
                Text(
                  'Izin tetap pilihan Anda. Pengingat akan berfungsi sesuai izin dan pengaturan perangkat.',
                  style: TextStyle(
                    color: context.muted,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  child: CheckboxListTile(
                    value: enablePrayerReminders,
                    onChanged: (value) =>
                        setState(() => enablePrayerReminders = value ?? false),
                    controlAffinity: ListTileControlAffinity.trailing,
                    title: const Text('Aktifkan pengingat lima waktu salat'),
                    subtitle: const Text(
                      'Bisa diubah kapan saja dari halaman Jadwal.',
                    ),
                    secondary: Icon(
                      Icons.notifications_active_outlined,
                      color: context.primary,
                    ),
                  ),
                ),
                if (!kIsWeb) ...[
                  const SizedBox(height: 10),
                  _SetupPermissionCard(
                    icon: Icons.notifications_active_outlined,
                    title: 'Notifikasi',
                    description: c.access.allowed
                        ? 'Izin notifikasi sudah aktif.'
                        : 'Agar pengingat dapat muncul di layar dan panel notifikasi.',
                    status: c.access.allowed ? 'Aktif' : 'Belum aktif',
                    actionLabel: c.access.allowed ? 'Sudah aktif' : 'Aktifkan',
                    onPressed: c.access.allowed || busy
                        ? null
                        : () => run(c.notifications.requestPermission),
                  ),
                  const SizedBox(height: 10),
                  _SetupPermissionCard(
                    icon: Icons.alarm_on_outlined,
                    title: 'Alarm tepat waktu',
                    description: c.access.exact
                        ? 'Izin alarm tepat waktu sudah aktif.'
                        : 'Membantu Android menjadwalkan pengingat lebih dekat ke waktu yang dipilih.',
                    status: c.access.exact ? 'Aktif' : 'Perlu diatur',
                    actionLabel: c.access.exact ? 'Sudah aktif' : 'Atur alarm',
                    onPressed: c.access.exact || busy
                        ? null
                        : () => run(c.notifications.requestExact),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.battery_saver_outlined,
                        color: context.primary,
                      ),
                      title: const Text('Aktivitas latar belakang'),
                      subtitle: const Text(
                        'Beberapa merek HP membatasi aplikasi yang berjalan di latar. Nama menu dapat berbeda.',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Bantu pengingat tetap berjalan'),
                          content: const Text(
                            'Jika pengingat sering terlambat, buka Setelan HP → Aplikasi → Ruang Ibadah → Baterai, lalu pilih penggunaan latar belakang yang diizinkan atau tanpa pembatasan jika pilihan itu tersedia. Pada beberapa merek, opsi “Mulai otomatis” ada di menu Baterai atau Manajemen aplikasi. Nama dan ketersediaannya berbeda pada tiap HP.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Mengerti'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                InfoPanel(
                  kIsWeb
                      ? 'Pengingat otomatis berjalan pada aplikasi Android. Data agenda tetap tersimpan di browser.'
                      : 'Notifikasi memakai prioritas tinggi di aplikasi. Mode Jangan Ganggu, kebijakan baterai, dan pengaturan khusus HP tetap dapat menunda atau membisukan bunyi. Tidak ada pengaturan yang dapat menjamin notifikasi selalu berbunyi.',
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: busy ? null : finish,
                  child: Text(busy ? 'Menyiapkan…' : 'Lanjut ke beranda'),
                ),
                TextButton(
                  onPressed: busy ? null : finish,
                  child: const Text('Lewati dulu, atur nanti'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SetupPermissionCard extends StatelessWidget {
  const _SetupPermissionCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.status,
    required this.actionLabel,
    required this.onPressed,
  });
  final IconData icon;
  final String title, description, status, actionLabel;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Row(
        children: [
          Icon(icon, color: context.primary, size: 25),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: TextStyle(
                    color: context.muted,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  status,
                  style: TextStyle(
                    color: context.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onPressed, child: Text(actionLabel)),
        ],
      ),
    ),
  );
}

class _Shell extends StatelessWidget {
  const _Shell({required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: IndexedStack(
              index: c.tab,
              children: [
                HomePage(controller: c),
                PrayerPage(controller: c),
                AgendaPage(controller: c),
                SettingsPage(controller: c),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: c.tab,
        onDestinationSelected: c.navigate,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.wb_twilight_outlined),
            selectedIcon: Icon(Icons.wb_twilight),
            label: 'Salat',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Agenda',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}

class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.controller});
  final AppController controller;
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  String cityId = 'banjarmasin';
  bool busy = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(28),
            children: [
              const SizedBox(height: 24),
              Container(
                height: 200,
                decoration: BoxDecoration(
                  color: forest,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Center(
                  child: SizedBox(width: 175, height: 190, child: MosqueArt()),
                ),
              ),
              const SizedBox(height: 32),
              const PageIntro(
                'Ruang Ibadah',
                'Lebih teratur.\nLebih hadir.',
                'Pengingat waktu salat dan kegiatan masjid, dekat dengan keseharian Anda.',
              ),
              DropdownButtonFormField<String>(
                initialValue: cityId,
                decoration: const InputDecoration(
                  labelText: 'Pilih wilayah jadwal salat',
                ),
                items: City.supported
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.id,
                        child: Text('${c.name} · ${c.zoneLabel}'),
                      ),
                    )
                    .toList(),
                onChanged: busy
                    ? null
                    : (v) => setState(() {
                        cityId = v!;
                      }),
              ),
              const SizedBox(height: 18),
              const Text(
                'Jadwal mengikuti pusat kota yang dipilih. Anda dapat mengubah wilayah dan mengaktifkan pengingat setelah masuk.',
              ),
              const SizedBox(height: 26),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() {
                          busy = true;
                        });
                        try {
                          await widget.controller.saveSettings(
                            widget.controller.settings.copyWith(
                              cityId: cityId,
                              onboarded: true,
                            ),
                            fetch: true,
                          );
                        } catch (_) {
                          if (context.mounted) {
                            showMessage(
                              context,
                              'Pengaturan belum tersimpan. Coba lagi.',
                            );
                          }
                        } finally {
                          if (mounted) {
                            setState(() {
                              busy = false;
                            });
                          }
                        }
                      },
                child: Text(busy ? 'Menyiapkan…' : 'Mulai langkah kebaikan'),
              ),
              const SizedBox(height: 20),
              Text(
                kIsWeb
                    ? 'Tanpa akun. Agenda tersimpan di browser ini.'
                    : 'Tanpa akun. Agenda tersimpan di HP Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
