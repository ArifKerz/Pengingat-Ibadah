import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'app/app.dart';
import 'app/app_controller.dart';
import 'app/theme.dart';
import 'core/database/app_database.dart';
import 'core/notifications/notification_service.dart';
import 'core/notifications/reminder_scheduler.dart';
import 'features/agenda/activity_api.dart';
import 'features/prayer/prayer_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  tzdata.initializeTimeZones();
  databaseFactory = databaseFactoryFfiWeb;
  await _start();
}

Future<void> _start() async {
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
    await controller.initialize();
    runApp(IbadahApp(controller: controller));
  } catch (error, stackTrace) {
    debugPrint('Web app startup failed: $error\n$stackTrace');
    runApp(
      MaterialApp(
        title: 'Ruang Ibadah',
        theme: ibadahTheme(Brightness.light),
        home: _StartupFailure(error: error),
      ),
    );
  }
}

class _StartupFailure extends StatelessWidget {
  const _StartupFailure({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.info_outline, size: 40),
              const SizedBox(height: 18),
              const Text(
                'Ruang Ibadah belum dapat dibuka di browser ini.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              SelectableText(
                error.toString(),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              FilledButton(onPressed: _start, child: const Text('Coba lagi')),
            ],
          ),
        ),
      ),
    ),
  );
}
