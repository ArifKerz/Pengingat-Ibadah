import '../time/app_clock.dart';

import 'package:flutter/widgets.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:workmanager/workmanager.dart';

import '../database/app_database.dart';
import '../notifications/notification_service.dart';
import '../notifications/reminder_scheduler.dart';
import '../../features/prayer/prayer_repository.dart';

@pragma('vm:entry-point')
void backgroundDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    tzdata.initializeTimeZones();
    AppDatabase? database;
    try {
      database = await AppDatabase.open();
      final settings = await database.settings();
      if (!settings.onboarded) return true;
      final result = await PrayerRepository(database)
          .load(settings.city, refresh: true);
      final notifications = NotificationService();
      await notifications.initialize();
      await ReminderScheduler(database, notifications).reconcile();
      await database.setValue(
        'last_background',
        AppClock.now().toUtc().toIso8601String(),
      );
      if (result.warning != null) {
        await database.setValue('background_error', result.warning!);
        return false;
      }
      await database.setValue('background_error', '');
      return true;
    } catch (_) {
      if (database != null) {
        await database.setValue(
          'background_error',
          'Pembaruan latar belakang belum berhasil.',
        );
      }
      return false;
    } finally {
      await database?.db.close();
    }
  });
}

Future<void> registerBackgroundWork() async {
  await Workmanager().initialize(backgroundDispatcher);
  await Workmanager().registerPeriodicTask(
    'ibadah-refresh-v1',
    'refresh-prayer-cache',
    frequency: const Duration(hours: 12),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    constraints: Constraints(networkType: NetworkType.connected),
  );
}
