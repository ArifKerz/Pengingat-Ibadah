import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:pengingatsolat/app/app.dart';
import 'package:pengingatsolat/core/time/app_clock.dart';
import 'package:pengingatsolat/app/app_controller.dart';
import 'package:pengingatsolat/core/database/app_database.dart';
import 'package:pengingatsolat/core/notifications/notification_service.dart';
import 'package:pengingatsolat/core/notifications/reminder_scheduler.dart';
import 'package:pengingatsolat/features/prayer/prayer_models.dart';
import 'package:pengingatsolat/features/prayer/prayer_repository.dart';
import 'package:pengingatsolat/features/settings/app_settings.dart';

class UiNotifications extends NotificationService {
  @override
  Future<NotificationAccess> access() async =>
      const NotificationAccess(allowed: false, exact: false);
}

class NoNotifications implements NotificationGateway {
  @override
  Future<NotificationAccess> access() async =>
      const NotificationAccess(allowed: false, exact: false);
  @override
  Future<Set<int>> pendingIds() async => {};
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> schedule(
    int id,
    String title,
    String body,
    DateTime at,
    String payload,
    bool exact,
  ) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  late AppController controller;
  setUpAll(() async {
    sqfliteFfiInit();
    tzdata.initializeTimeZones();
    await initializeDateFormatting('id_ID');
    for (final entry in {
      'IbadahSans': [
        'assets/fonts/Roboto-Regular.ttf',
        'assets/fonts/Roboto-Medium.ttf',
        'assets/fonts/Roboto-Bold.ttf',
      ],
      'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final path in entry.value) {
        loader.addFont(rootBundle.load(path));
      }
      await loader.load();
    }
  });
  setUp(() async {
    AppClock.now = () => DateTime.utc(2026, 12, 15, 1, 0);
    SharedPreferences.setMockInitialValues({});
    database = AppDatabase(
      await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: AppDatabase.createSchema,
        ),
      ),
    );
    controller = AppController(
      database,
      PrayerRepository(database),
      UiNotifications(),
      ReminderScheduler(database, NoNotifications()),
    );
    await controller.initialize();
  });
  tearDown(() async {
    AppClock.now = DateTime.now;
    Get.reset();
    await database.db.close();
  });

  testWidgets('onboarding renders without asking permissions', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(IbadahApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('Lebih teratur.\nLebih hadir.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(IbadahApp),
      matchesGoldenFile('goldens/onboarding.png'),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('navigation, empty states, dark mode and small-screen layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    controller.settings = const AppSettings(onboarded: true);
    controller.prayerData = const PrayerLoad(
      [],
      warning: 'Tidak ada koneksi. Data uji tampilan.',
    );
    controller.prayerFuture = Future.value(controller.prayerData);
    await tester.pumpWidget(IbadahApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('Assalamu’alaikum.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(IbadahApp),
      matchesGoldenFile('goldens/home-empty.png'),
    );
    await tester.tap(find.text('Agenda').last);
    await tester.pumpAndSettle();
    expect(find.text('Mulai dari satu kegiatan'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(IbadahApp),
      matchesGoldenFile('goldens/agenda-empty.png'),
    );
    await tester.tap(find.text('Pengaturan').last);
    await tester.pumpAndSettle();
    expect(find.text('Wilayah jadwal'), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.themeMode = ThemeMode.dark;
    controller.update();
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(IbadahApp),
      matchesGoldenFile('goldens/settings-dark.png'),
    );
    tester.view.physicalSize = const Size(320, 720);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'recorded API fixture renders real schedule with no seeded activities',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fixture = jsonDecode(
        File('test/fixtures/aladhan-banjarmasin-2026-12.json')
            .readAsStringSync(),
      );
      final days = (fixture['data'] as List)
          .map(
            (j) => PrayerDay.fromApi(
              j,
              City.supported.first,
              DateTime.utc(2026, 12, 15),
            ),
          )
          .toList();
      controller.settings = const AppSettings(onboarded: true);
      controller.prayerData = PrayerLoad(days);
      controller.prayerFuture = Future.value(controller.prayerData);
      await tester.pumpWidget(IbadahApp(controller: controller));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(IbadahApp),
        matchesGoldenFile('goldens/home-schedule.png'),
      );
      controller.navigate(1);
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(IbadahApp),
        matchesGoldenFile('goldens/prayer-schedule.png'),
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
