import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:pengingatsolat/features/prayer/prayer_models.dart';
import 'package:pengingatsolat/features/prayer/prayer_repository.dart';
import 'package:pengingatsolat/features/agenda/activity.dart';
import 'package:pengingatsolat/features/settings/app_settings.dart';
import 'package:pengingatsolat/core/notifications/reminder_scheduler.dart';

class FixtureAdapter implements HttpClientAdapter {
  FixtureAdapter(this.body, {this.status = 200});
  final String body;
  final int status;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    body,
    status,
    headers: {
      'content-type': ['application/json'],
    },
  );
  @override
  void close({bool force = false}) {}
}

void main() {
  late Map<String, dynamic> fixture;
  final city = City.supported.first;
  setUpAll(() {
    tzdata.initializeTimeZones();
    fixture = jsonDecode(
      File('test/fixtures/aladhan-banjarmasin-2026-12.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });
  test(
    'recorded real API response parses all 31 days including WITA suffix',
    () async {
      final dio = Dio()
        ..httpClientAdapter = FixtureAdapter(jsonEncode(fixture));
      final days = await PrayerApi(dio: dio).month(city, 2026, 12);
      expect(days, hasLength(31));
      expect(days.first.localDate, '2026-12-01');
      expect(days.first.times.first.at, DateTime.utc(2026, 11, 30, 20, 38));
      expect(clockLabel(days.first.times.first.at, city), '04:38');
    },
  );
  test('rejects malformed time, missing prayer and wrong timezone', () {
    for (final mutate in <void Function(Map<String, dynamic>)>[
      (j) => j['timings']['Fajr'] = '25:01 (WITA)',
      (j) => j['timings'].remove('Isha'),
      (j) => j['meta']['timezone'] = 'Asia/Jakarta',
    ]) {
      final json =
          jsonDecode(jsonEncode(fixture['data'][0])) as Map<String, dynamic>;
      mutate(json);
      expect(
        () => PrayerDay.fromApi(json, city, DateTime.now()),
        throwsFormatException,
      );
    }
  });
  test('incomplete month is rejected before any cache commit', () async {
    final invalid = {
      ...fixture,
      'data': [fixture['data'][0]],
    };
    final dio = Dio()..httpClientAdapter = FixtureAdapter(jsonEncode(invalid));
    expect(
      PrayerApi(dio: dio).month(city, 2026, 12),
      throwsA(isA<ApiException>()),
    );
  });
  test('HTTP throttling maps to an actionable application error', () async {
    final dio = Dio()..httpClientAdapter = FixtureAdapter('{}', status: 429);
    expect(
      PrayerApi(dio: dio).month(city, 2026, 12),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('Terlalu banyak'),
        ),
      ),
    );
  });
  test(
    'offset across midnight uses UTC and excludes past, disabled and old city',
    () {
      final now = DateTime.utc(2026, 12, 14, 15, 50);
      final day = PrayerDay(
        cityId: city.id,
        localDate: '2026-12-15',
        zone: city.zone,
        fetchedAt: now,
        times: [PrayerTime(Prayer.fajr, DateTime.utc(2026, 12, 14, 16, 5))],
      );
      final settings = AppSettings(
        prayerReminders: {'fajr'},
        offsetMinutes: 10,
      );
      final jobs = planReminders(settings, [day], [], now);
      expect(jobs.single.at, DateTime.utc(2026, 12, 14, 15, 55));
      expect(
        planReminders(settings.copyWith(cityId: 'jakarta'), [day], [], now),
        isEmpty,
      );
      expect(planReminders(const AppSettings(), [day], [], now), isEmpty);
      expect(
        planReminders(settings, [day], [], now.add(const Duration(minutes: 6))),
        isEmpty,
      );
    },
  );
  test('one-minute prayer reminder is planned before the API prayer time', () {
    final now = DateTime.utc(2026, 12, 14, 15, 50);
    final day = PrayerDay(
      cityId: city.id,
      localDate: '2026-12-15',
      zone: city.zone,
      fetchedAt: now,
      times: [PrayerTime(Prayer.fajr, DateTime.utc(2026, 12, 14, 16, 5))],
    );
    final jobs = planReminders(
      AppSettings(prayerReminders: {'fajr'}, offsetMinutes: 1),
      [day],
      [],
      now,
    );
    expect(jobs.single.at, DateTime.utc(2026, 12, 14, 16, 4));
    expect(jobs.single.payload, 'prayer:fajr');
  });
  test('completed activities never produce a reminder', () {
    final now = DateTime.utc(2026, 12, 15);
    final a = Activity(
      id: 8,
      title: 'Fixture',
      category: 'Kajian',
      place: 'Fixture',
      startsAt: now.add(const Duration(hours: 2)),
      zone: city.zone,
      completed: true,
    );
    expect(planReminders(const AppSettings(), [], [a], now), isEmpty);
  });

  test(
    'activity repeat reminders are spaced by the selected minute interval',
    () {
      final now = DateTime.utc(2026, 12, 15);
      final activity = Activity(
        id: 8,
        title: 'Kajian selepas Magrib',
        category: 'Kajian',
        place: 'Masjid',
        startsAt: now.add(const Duration(hours: 2)),
        zone: city.zone,
        offsetMinutes: 0,
      );
      final plan = planReminders(
        const AppSettings(activityRepeatMinutes: 1),
        [],
        [activity],
        now,
      );

      expect(plan, hasLength(6));
      expect(plan.first.at, activity.startsAt);
      for (var index = 1; index < plan.length; index++) {
        expect(
          plan[index].at.difference(plan[index - 1].at),
          const Duration(minutes: 1),
        );
        expect(plan[index].payload, 'activity:8');
      }
    },
  );
}
