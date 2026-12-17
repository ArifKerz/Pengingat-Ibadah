import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:pengingatsolat/core/database/app_database.dart';
import 'package:pengingatsolat/core/notifications/notification_service.dart';
import 'package:pengingatsolat/core/notifications/reminder_scheduler.dart';
import 'package:pengingatsolat/features/agenda/activity.dart';
import 'package:pengingatsolat/features/prayer/prayer_models.dart';

class FakeGateway implements NotificationGateway {
  bool allowed = true, exact = true, failSchedule = false;
  final pending = <int, DateTime>{};
  int scheduleCalls = 0;
  @override
  Future<NotificationAccess> access() async =>
      NotificationAccess(allowed: allowed, exact: exact);
  @override
  Future<Set<int>> pendingIds() async => pending.keys.toSet();
  @override
  Future<void> cancel(int id) async {
    pending.remove(id);
  }

  @override
  Future<void> schedule(
    int id,
    String title,
    String body,
    DateTime at,
    String payload,
    bool exact,
  ) async {
    if (failSchedule) throw StateError('simulated platform failure');
    pending[id] = at;
    scheduleCalls++;
  }
}

void main() {
  late AppDatabase database;
  late FakeGateway gateway;
  late ReminderScheduler scheduler;
  setUpAll(() {
    sqfliteFfiInit();
    tzdata.initializeTimeZones();
  });
  setUp(() async {
    database = AppDatabase(
      await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: AppDatabase.createSchema,
        ),
      ),
    );
    gateway = FakeGateway();
    scheduler = ReminderScheduler(database, gateway);
  });
  tearDown(() async {
    await database.db.close();
  });
  Activity activity({int? id, int hours = 3}) => Activity(
    id: id,
    title: 'Kajian uji',
    category: 'Kajian',
    place: 'Tempat uji',
    startsAt: DateTime.now().toUtc().add(Duration(hours: hours)),
    zone: 'Asia/Makassar',
  );

  test(
    'CRUD edit uses new values; stable job replaces old time; delete cancels',
    () async {
      final id = await database.saveActivity(activity());
      await scheduler.reconcile();
      final notificationId = gateway.pending.keys.single;
      final previous = gateway.pending[notificationId]!;
      await scheduler.reconcile();
      expect(
        gateway.scheduleCalls,
        1,
        reason: 'unchanged reconciliation must be idempotent',
      );
      await database.saveActivity(activity(id: id, hours: 4));
      await scheduler.reconcile();
      expect(gateway.pending.keys.single, notificationId);
      expect(gateway.pending[notificationId]!.isAfter(previous), isTrue);
      expect(
        (await database.activities()).single.startsAt,
        (await database.activity(id))!.startsAt,
      );
      await database.deleteActivity(id);
      await scheduler.reconcile();
      expect(gateway.pending, isEmpty);
      expect(await database.db.query('notification_jobs'), isEmpty);
    },
  );

  test(
    'server cache keeps local rows and reconciles server IDs separately',
    () async {
      final localId = await database.saveActivity(activity());
      final remote = Activity(
        serverId: 420,
        title: 'Kajian dari server',
        category: 'Kajian',
        place: 'Masjid',
        startsAt: DateTime.utc(2026, 12, 20, 11),
        zone: 'Asia/Makassar',
      );

      var rows = await database.reconcileRemoteActivities([remote]);
      expect(rows, hasLength(2));
      expect(
        rows.where((value) => value.id == localId).single.serverId,
        isNull,
      );
      final cached = rows.where((value) => value.serverId == 420).single;
      expect(cached.title, 'Kajian dari server');

      rows = await database.reconcileRemoteActivities([
        Activity(
          serverId: 420,
          title: 'Judul diperbarui di server',
          category: 'Kajian',
          place: 'Masjid',
          startsAt: DateTime.utc(2026, 12, 20, 12),
          zone: 'Asia/Makassar',
        ),
      ]);
      expect(rows, hasLength(2));
      expect(
        rows.where((value) => value.serverId == 420).single.id,
        cached.id,
        reason: 'the local reminder/cache ID remains stable',
      );
      expect(
        rows.where((value) => value.serverId == 420).single.title,
        'Judul diperbarui di server',
      );

      rows = await database.reconcileRemoteActivities([]);
      expect(rows, hasLength(1));
      expect(rows.single.id, localId);
    },
  );

  test('activity API JSON preserves UTC time and remote identifier', () {
    final original = Activity(
      serverId: 12,
      title: 'Kajian',
      category: 'Kajian',
      place: 'Masjid',
      startsAt: DateTime.utc(2026, 12, 20, 11, 15),
      zone: 'Asia/Makassar',
      reminder: false,
      completed: true,
      origin: 'ocr',
    );
    final json = original.toApiJson()..['id'] = 12;
    final restored = Activity.fromApiJson(Map<String, dynamic>.from(json));

    expect(restored.serverId, 12);
    expect(restored.startsAt, original.startsAt);
    expect(restored.reminder, isFalse);
    expect(restored.completed, isTrue);
    expect(restored.origin, 'ocr');
  });

  test(
    'schedule failure preserves intent and next reconciliation recovers',
    () async {
      await database.saveActivity(activity());
      gateway.failSchedule = true;
      await expectLater(scheduler.reconcile(), throwsStateError);
      final job = (await database.db.query('notification_jobs')).single;
      expect(job['applied'], 'error');
      gateway.failSchedule = false;
      await scheduler.reconcile();
      expect(gateway.pending.keys.single, job['id']);
      expect(
        (await database.db.query('notification_jobs')).single['last_error'],
        isNull,
      );
    },
  );

  test(
    'permission denied preserves data; granting permission recovers same job',
    () async {
      await database.saveActivity(activity());
      gateway.allowed = false;
      await scheduler.reconcile();
      final row = (await database.db.query('notification_jobs')).single;
      expect(row['applied'], 'blocked');
      expect(await database.activities(), hasLength(1));
      gateway.allowed = true;
      gateway.exact = false;
      await scheduler.reconcile();
      expect(gateway.pending.keys.single, row['id']);
      expect(
        (await database.db.query('notification_jobs')).single['applied'],
        'inexact',
      );
    },
  );

  test(
    'opening an activity alert cancels its remaining one-minute repeats',
    () async {
      await database.saveSettings(
        (await database.settings()).copyWith(activityRepeatMinutes: 1),
      );
      final id = await database.saveActivity(activity());
      await scheduler.reconcile();
      expect(gateway.pending, hasLength(6));

      await scheduler.acknowledgeActivityReminders(id);

      expect(gateway.pending, isEmpty);
      expect(await database.db.query('notification_jobs'), isEmpty);
    },
  );

  test('lease serializes independent schedulers', () async {
    final log = <int>[];
    await Future.wait([
      database.exclusive(() async {
        log.add(1);
        await Future<void>.delayed(const Duration(milliseconds: 40));
        log.add(2);
      }),
      database.exclusive(() async {
        log.add(3);
      }),
    ]);
    expect(log, [1, 2, 3]);
  });

  test(
    'SQLite cache stores normalized prayer times without duplicates',
    () async {
      final data = jsonDecode(
        File('test/fixtures/aladhan-banjarmasin-2026-12.json')
            .readAsStringSync(),
      );
      final city = City.supported.first;
      final day = PrayerDay.fromApi(data['data'][0], city, DateTime.now());
      await database.savePrayerDays([day]);
      await database.savePrayerDays([day]);
      final cached = await database.prayerDays(
        city,
        '2026-12-01',
        '2026-12-01',
      );
      expect(cached, hasLength(1));
      expect(cached.single.times, hasLength(5));
      expect(cached.single.times.first.at, day.times.first.at);
      expect(
        await database.prayerDays(
          City.byId('jakarta'),
          '2026-12-01',
          '2026-12-01',
        ),
        isEmpty,
      );
    },
  );

  test('offline cache never substitutes yesterday for today', () async {
    final data = jsonDecode(
      File('test/fixtures/aladhan-banjarmasin-2026-12.json').readAsStringSync(),
    );
    final city = City.supported.first;
    await database.savePrayerDays([
      PrayerDay.fromApi(data['data'][0], city, DateTime.now()),
    ]);
    // Exact date lookup demonstrates no implicit fallback to latest row.
    expect(
      await database.prayerDays(city, '2026-12-02', '2026-12-02'),
      isEmpty,
    );
  });
}
