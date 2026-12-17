import '../time/app_clock.dart';

import 'dart:convert';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../features/agenda/activity.dart';
import '../../features/prayer/prayer_models.dart';
import '../../features/settings/app_settings.dart';

class AppDatabase {
  AppDatabase(this.db);
  final Database db;
  static Future<AppDatabase> open() async => AppDatabase(
    await openDatabase(
      p.join(await getDatabasesPath(), 'pengingat_ibadah.db'),
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: createSchema,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE activities ADD COLUMN server_id INTEGER',
          );
          await db.execute(
            'CREATE UNIQUE INDEX activity_server_id ON activities(server_id)',
          );
        }
      },
    ),
  );

  static Future<void> createSchema(Database db, int version) async {
    await db.execute(
      'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
    );
    await db.execute(
      '''CREATE TABLE activities (
      id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL,
      category TEXT NOT NULL, place TEXT NOT NULL, starts_at INTEGER NOT NULL,
      timezone TEXT NOT NULL, notes TEXT NOT NULL, offset_minutes INTEGER NOT NULL,
      reminder INTEGER NOT NULL, completed INTEGER NOT NULL, origin TEXT NOT NULL,
      server_id INTEGER)''',
    );
    await db.execute(
      'CREATE UNIQUE INDEX activity_server_id ON activities(server_id)',
    );
    await db.execute('CREATE INDEX activity_time ON activities(starts_at)');
    await db.execute('''CREATE TABLE prayer_days (
      id INTEGER PRIMARY KEY AUTOINCREMENT, city_id TEXT NOT NULL,
      local_date TEXT NOT NULL, timezone TEXT NOT NULL, fetched_at INTEGER NOT NULL,
      source TEXT NOT NULL DEFAULT 'aladhan', method INTEGER NOT NULL DEFAULT 20,
      UNIQUE(city_id, local_date, source, method))''');
    await db.execute(
      '''CREATE TABLE prayer_times (
      id INTEGER PRIMARY KEY AUTOINCREMENT, day_id INTEGER NOT NULL
      REFERENCES prayer_days(id) ON DELETE CASCADE,
      prayer TEXT NOT NULL, at_utc INTEGER NOT NULL, UNIQUE(day_id, prayer))''',
    );
    await db.execute('''CREATE TABLE notification_jobs (
      id INTEGER PRIMARY KEY AUTOINCREMENT, logical_key TEXT NOT NULL UNIQUE,
      title TEXT NOT NULL, body TEXT NOT NULL, payload TEXT NOT NULL,
      trigger_at INTEGER NOT NULL, desired INTEGER NOT NULL DEFAULT 1,
      applied TEXT NOT NULL DEFAULT 'pending', last_error TEXT)''');
    await db.execute(
      '''CREATE TABLE leases (
      name TEXT PRIMARY KEY, owner TEXT NOT NULL, expires_at INTEGER NOT NULL)''',
    );
  }

  Future<AppSettings> settings() async {
    final rows = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: ['app'],
    );
    return rows.isEmpty
        ? const AppSettings()
        : AppSettings.fromJson(
            jsonDecode(rows.first['value'] as String) as Map<String, dynamic>,
          );
  }

  Future<void> saveSettings(AppSettings settings) async {
    await db.insert('settings', {
      'key': 'app',
      'value': jsonEncode(settings.toJson()),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> value(String key) async {
    final rows = await db.query('settings', where: 'key = ?', whereArgs: [key]);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setValue(String key, String value) async {
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Activity>> activities() async => (await db.query(
    'activities',
    orderBy: 'starts_at ASC',
  )).map(Activity.fromMap).toList();
  Future<Activity?> activity(int id) async {
    final rows = await db.query('activities', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Activity.fromMap(rows.first);
  }

  Future<int> saveActivity(Activity value) async {
    if (value.id == null) return db.insert('activities', value.toMap());
    final count = await db.update(
      'activities',
      value.toMap(),
      where: 'id = ?',
      whereArgs: [value.id],
    );
    if (count == 0) throw StateError('Kegiatan sudah dihapus.');
    return value.id!;
  }

  /// Reconciles only server-owned rows. Local-only rows are never removed or
  /// uploaded implicitly when the REST API becomes available.
  Future<List<Activity>> reconcileRemoteActivities(
    List<Activity> remoteActivities,
  ) async {
    await db.transaction((txn) async {
      for (final value in remoteActivities) {
        final serverId = value.serverId;
        if (serverId == null) {
          throw StateError('Data dari server tidak memiliki ID.');
        }
        final rows = await txn.query(
          'activities',
          columns: ['id'],
          where: 'server_id = ?',
          whereArgs: [serverId],
        );
        if (rows.isEmpty) {
          await txn.insert('activities', value.toMap());
        } else {
          await txn.update(
            'activities',
            value.toMap(),
            where: 'id = ?',
            whereArgs: [rows.single['id']],
          );
        }
      }

      final cached = await txn.query(
        'activities',
        columns: ['id', 'server_id'],
        where: 'server_id IS NOT NULL',
      );
      final remoteIds = remoteActivities.map((value) => value.serverId).toSet();
      for (final row in cached) {
        if (!remoteIds.contains(row['server_id'] as int)) {
          await txn.delete(
            'activities',
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
    });
    return activities();
  }

  Future<Activity> cacheRemoteActivity(Activity value) async {
    final serverId = value.serverId;
    if (serverId == null) throw StateError('Kegiatan server tidak memiliki ID.');
    return db.transaction((txn) async {
      final rows = await txn.query(
        'activities',
        columns: ['id'],
        where: 'server_id = ?',
        whereArgs: [serverId],
      );
      late final int localId;
      if (rows.isEmpty) {
        localId = await txn.insert('activities', value.toMap());
      } else {
        localId = rows.single['id'] as int;
        await txn.update(
          'activities',
          value.toMap(),
          where: 'id = ?',
          whereArgs: [localId],
        );
      }
      final saved = await txn.query(
        'activities',
        where: 'id = ?',
        whereArgs: [localId],
      );
      return Activity.fromMap(saved.single);
    });
  }

  Future<void> deleteActivity(int id) async {
    await db.delete('activities', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> savePrayerDays(List<PrayerDay> days) async {
    await db.transaction((txn) async {
      for (final day in days) {
        // Keep day IDs stable so consumers never rely on replacement semantics.
        await txn.insert('prayer_days', {
          'city_id': day.cityId,
          'local_date': day.localDate,
          'timezone': day.zone,
          'fetched_at': day.fetchedAt.millisecondsSinceEpoch,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        final row = (await txn.query(
          'prayer_days',
          where: 'city_id = ? AND local_date = ? AND source = ? AND method = ?',
          whereArgs: [day.cityId, day.localDate, 'aladhan', 20],
        )).single;
        final id = row['id'] as int;
        await txn.update(
          'prayer_days',
          {'fetched_at': day.fetchedAt.millisecondsSinceEpoch},
          where: 'id = ?',
          whereArgs: [id],
        );
        for (final time in day.times) {
          await txn.insert('prayer_times', {
            'day_id': id,
            'prayer': time.prayer.name,
            'at_utc': time.at.millisecondsSinceEpoch,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<PrayerDay>> prayerDays(City city, String from, String to) async {
    final rows = await db.query(
      'prayer_days',
      where: 'city_id = ? AND local_date >= ? AND local_date <= ? AND source = ? AND method = ?',
      whereArgs: [city.id, from, to, 'aladhan', 20],
      orderBy: 'local_date',
    );
    final result = <PrayerDay>[];
    for (final row in rows) {
      final times = await db.query(
        'prayer_times',
        where: 'day_id = ?',
        whereArgs: [row['id']],
      );
      if (times.length != 5) continue;
      result.add(
        PrayerDay(
          cityId: city.id,
          localDate: row['local_date'] as String,
          zone: row['timezone'] as String,
          fetchedAt: DateTime.fromMillisecondsSinceEpoch(
            row['fetched_at'] as int,
            isUtc: true,
          ),
          times:
              times
                  .map(
                    (t) => PrayerTime(
                      Prayer.values.byName(t['prayer'] as String),
                      DateTime.fromMillisecondsSinceEpoch(
                        t['at_utc'] as int,
                        isUtc: true,
                      ),
                    ),
                  )
                  .toList()
                ..sort((a, b) => a.at.compareTo(b.at)),
        ),
      );
    }
    return result;
  }

  /// Cross-isolate lease: never hold a SQL transaction while calling platform plugins.
  Future<T> exclusive<T>(Future<T> Function() action) async {
    final owner =
        '${AppClock.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
    var acquired = false;
    for (var attempt = 0; attempt < 20; attempt++) {
      acquired = await db.transaction((txn) async {
        final now = AppClock.now().millisecondsSinceEpoch;
        await txn.delete('leases', where: 'expires_at < ?', whereArgs: [now]);
        await txn.insert('leases', {
          'name': 'scheduler',
          'owner': owner,
          'expires_at': now + const Duration(minutes: 5).inMilliseconds,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        final rows = await txn.query(
          'leases',
          where: 'name = ?',
          whereArgs: ['scheduler'],
        );
        return rows.single['owner'] == owner;
      });
      if (acquired) break;
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    if (!acquired) {
      throw StateError('Pembaruan lain masih berjalan. Coba lagi sebentar.');
    }
    try {
      return await action();
    } finally {
      await db.delete(
        'leases',
        where: 'name = ? AND owner = ?',
        whereArgs: ['scheduler', owner],
      );
    }
  }
}
