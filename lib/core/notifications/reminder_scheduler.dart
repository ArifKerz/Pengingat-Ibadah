import '../time/app_clock.dart';

import 'package:sqflite/sqflite.dart';

import '../../features/agenda/activity.dart';
import '../../features/prayer/prayer_models.dart';
import '../../features/settings/app_settings.dart';
import '../database/app_database.dart';
import 'notification_service.dart';

class PlannedReminder {
  const PlannedReminder(this.key, this.title, this.body, this.at, this.payload);
  final String key, title, body, payload;
  final DateTime at;
}

List<PlannedReminder> planReminders(
  AppSettings settings,
  List<PrayerDay> days,
  List<Activity> activities,
  DateTime now,
) {
  final end = now.add(const Duration(days: 7));
  final plan = <PlannedReminder>[];
  for (final day in days.where((d) => d.cityId == settings.cityId)) {
    for (final time in day.times) {
      if (!settings.enabled(time.prayer)) continue;
      final at = time.at.subtract(Duration(minutes: settings.offsetMinutes));
      if (!at.isAfter(now) || !at.isBefore(end)) continue;
      plan.add(
        PlannedReminder(
          'prayer:${settings.cityId}:${day.localDate}:${time.prayer.name}',
          settings.offsetMinutes == 0
              ? 'Waktu ${time.prayer.label}'
              : '${time.prayer.label} sebentar lagi',
          '${time.prayer.label} pukul ${clockLabel(time.at, settings.city)} ${settings.city.zoneLabel} · ${settings.city.name}',
          at,
          'prayer:${time.prayer.name}',
        ),
      );
    }
  }
  for (final activity in activities) {
    if (activity.id == null || !activity.reminder || activity.completed) {
      continue;
    }
    final at = activity.startsAt.subtract(
      Duration(minutes: activity.offsetMinutes),
    );
    if (!at.isAfter(now) || !at.isBefore(end)) continue;
    final repeats = settings.activityRepeatMinutes == 0 ? 0 : 5;
    for (var repeat = 0; repeat <= repeats; repeat++) {
      final reminderAt = at.add(
        Duration(minutes: settings.activityRepeatMinutes * repeat),
      );
      if (!reminderAt.isAfter(now) || !reminderAt.isBefore(end)) continue;
      plan.add(
        PlannedReminder(
          'activity:${activity.id}:$repeat',
          activity.title,
          repeat > 0
              ? 'Pengingat ulang · ${activity.place}'
              : activity.offsetMinutes == 0
              ? 'Kegiatan dimulai sekarang · ${activity.place}'
              : 'Dimulai ${activity.offsetMinutes} menit lagi · ${activity.place}',
          reminderAt,
          'activity:${activity.id}',
        ),
      );
    }
  }
  return plan..sort((a, b) => a.at.compareTo(b.at));
}

class ReminderScheduler {
  ReminderScheduler(this.database, this.notifications);
  final AppDatabase database;
  final NotificationGateway notifications;
  Future<void> reconcile() => database.exclusive(reconcileLocked);

  /// Caller must hold database.exclusive when mutating settings/activities.
  Future<void> reconcileLocked() async {
    final settings = await database.settings();
    final city = settings.city;
    final now = AppClock.now().toUtc();
    final days = await database.prayerDays(
      city,
      dateKey(city.now()),
      dateKey(city.now().add(const Duration(days: 7))),
    );
    final plan = planReminders(
      settings,
      days,
      await database.activities(),
      now,
    );
    await database.db.transaction((txn) async {
      await txn.update('notification_jobs', {'desired': 0});
      for (final item in plan) {
        await txn.insert('notification_jobs', {
          'logical_key': item.key,
          'title': item.title,
          'body': item.body,
          'payload': item.payload,
          'trigger_at': item.at.millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        final old = (await txn.query(
          'notification_jobs',
          where: 'logical_key = ?',
          whereArgs: [item.key],
        )).single;
        final changed =
            old['trigger_at'] != item.at.millisecondsSinceEpoch ||
            old['title'] != item.title ||
            old['body'] != item.body ||
            old['payload'] != item.payload;
        await txn.update(
          'notification_jobs',
          {
            'desired': 1,
            'title': item.title,
            'body': item.body,
            'payload': item.payload,
            'trigger_at': item.at.millisecondsSinceEpoch,
            if (changed) 'applied': 'pending',
          },
          where: 'id = ?',
          whereArgs: [old['id']],
        );
      }
    });
    final access = await notifications.access();
    final pending = await notifications.pendingIds();
    final jobs = await database.db.query('notification_jobs');
    var failed = 0;
    for (final job in jobs) {
      final id = job['id'] as int;
      try {
        if (job['desired'] == 0 || !access.allowed) {
          await notifications.cancel(id);
          if (job['desired'] == 0) {
            await database.db.delete(
              'notification_jobs',
              where: 'id = ?',
              whereArgs: [id],
            );
          } else {
            await database.db.update(
              'notification_jobs',
              {
                'applied': 'blocked',
                'last_error': 'Izin notifikasi belum aktif',
              },
              where: 'id = ?',
              whereArgs: [id],
            );
          }
          continue;
        }
        final mode = access.exact ? 'exact' : 'inexact';
        if (job['applied'] == mode && pending.contains(id)) continue;
        final at = DateTime.fromMillisecondsSinceEpoch(
          job['trigger_at'] as int,
          isUtc: true,
        );
        if (!at.isAfter(AppClock.now().toUtc())) {
          await notifications.cancel(id);
          await database.db.update(
            'notification_jobs',
            {'applied': 'delivered'},
            where: 'id = ?',
            whereArgs: [id],
          );
          continue;
        }
        // Same integer ID replaces the old OS alarm atomically at the plugin boundary.
        await notifications.schedule(
          id,
          job['title'] as String,
          job['body'] as String,
          at,
          job['payload'] as String,
          access.exact,
        );
        await database.db.update(
          'notification_jobs',
          {'applied': mode, 'last_error': null},
          where: 'id = ?',
          whereArgs: [id],
        );
      } catch (_) {
        failed++;
        await database.db.update(
          'notification_jobs',
          {
            'applied': 'error',
            'last_error': 'Gagal menerapkan pengingat. Coba jadwalkan ulang.',
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
    await database.setValue(
      'last_reconcile',
      AppClock.now().toUtc().toIso8601String(),
    );
    if (failed > 0) {
      throw StateError('$failed pengingat belum berhasil diterapkan.');
    }
  }

  /// Stops all upcoming repeat alerts after the user opens one activity alert.
  Future<void> acknowledgeActivityReminders(int activityId) async {
    await database.exclusive(() async {
      final jobs = await database.db.query(
        'notification_jobs',
        columns: ['id'],
        where: 'payload = ? AND logical_key LIKE ?',
        whereArgs: ['activity:$activityId', 'activity:$activityId:%'],
      );
      for (final job in jobs) {
        final id = job['id'] as int;
        await notifications.cancel(id);
        await database.db.delete(
          'notification_jobs',
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });
  }
}
