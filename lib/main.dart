import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'app/app.dart';
import 'app/app_controller.dart';
import 'app/theme.dart';
import 'core/background/background_service.dart';
import 'core/database/app_database.dart';
import 'core/notifications/notification_service.dart';
import 'core/notifications/reminder_scheduler.dart';
import 'features/agenda/activity_api.dart';
import 'features/prayer/prayer_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  tzdata.initializeTimeZones();
  if (kIsWeb || !Platform.isAndroid) {
    runApp(
      MaterialApp(
        theme: ibadahTheme(Brightness.light),
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                kIsWeb
                    ? 'Untuk versi web, jalankan entry point lib/main_web.dart. Pilih konfigurasi Chrome · Web entry point di VS Code.'
                    : 'Versi ini ditujukan untuk Android. Jalankan di HP atau emulator Android untuk menggunakan database, OCR, dan pengingat.',
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  await bootstrap();
}

Future<void> bootstrap() async {
  try {
    final database = await AppDatabase.open();
    final notifications = NotificationService();
    await notifications.initialize();
    final controller = AppController(
      database,
      PrayerRepository(database),
      notifications,
      ReminderScheduler(database, notifications),
      activityApi: DioActivityApi(),
    );
    // Keep the first frame independent of network access and notification
    // reconciliation. Both can take noticeably longer on older phones.
    await controller.initialize(loadActivityServer: false);
    runApp(IbadahApp(controller: controller));
    unawaited(controller.initializeDeferred());
    unawaited(_registerBackgroundWork(database, controller));
  } catch (_) {
    runApp(
      MaterialApp(
        theme: ibadahTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.info_outline, size: 40),
                  const SizedBox(height: 18),
                  const Text(
                    'Aplikasi belum dapat disiapkan. Data yang tersimpan tidak dihapus.',
                  ),
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: bootstrap,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _registerBackgroundWork(
  AppDatabase database,
  AppController controller,
) async {
  try {
    await registerBackgroundWork();
  } catch (_) {
    const message =
        'Pembaruan latar belakang belum aktif. Buka aplikasi untuk memperbarui jadwal.';
    await database.setValue('background_error', message);
    controller.backgroundError = message;
    controller.update();
  }
}
