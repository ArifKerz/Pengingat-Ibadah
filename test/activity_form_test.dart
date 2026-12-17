import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pengingatsolat/app/app_controller.dart';
import 'package:pengingatsolat/app/theme.dart';
import 'package:pengingatsolat/core/database/app_database.dart';
import 'package:pengingatsolat/core/time/app_clock.dart';
import 'package:pengingatsolat/core/notifications/notification_service.dart';
import 'package:pengingatsolat/core/notifications/reminder_scheduler.dart';
import 'package:pengingatsolat/features/agenda/activity.dart';
import 'package:pengingatsolat/features/agenda/activity_form.dart';
import 'package:pengingatsolat/features/prayer/prayer_repository.dart';

class RecordingController extends AppController {
  RecordingController(AppDatabase db, NotificationService n)
    : super(db, PrayerRepository(db), n, ReminderScheduler(db, n));
  Activity? saved;
  @override
  Future<void> saveActivity(Activity value) async {
    saved = value;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase database;
  setUpAll(() async {
    sqfliteFfiInit();
    tzdata.initializeTimeZones();
    await initializeDateFormatting('id_ID');
    final font = FontLoader('IbadahSans')
      ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  setUp(() async {
    AppClock.now = () => DateTime.utc(2026, 12, 15, 1);
    database = AppDatabase(
      await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: AppDatabase.createSchema,
        ),
      ),
    );
  });
  tearDown(() async {
    Get.reset();
    AppClock.now = DateTime.now;
    await database.db.close();
  });
  testWidgets(
    'edit form saves the new title and notes rather than stale model values',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = RecordingController(database, NotificationService());
      final original = Activity(
        id: 7,
        title: 'Judul lama',
        category: 'Kajian',
        place: 'Masjid uji',
        startsAt: DateTime.utc(2026, 12, 15, 12),
        zone: 'Asia/Makassar',
        notes: 'Catatan lama',
        reminder: false,
      );
      await tester.pumpWidget(
        GetMaterialApp(
          theme: ibadahTheme(Brightness.light),
          locale: const Locale('id', 'ID'),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ActivityForm(controller: c, initial: original),
                  ),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Buka'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(Scaffold).last,
        matchesGoldenFile('goldens/activity-form.png'),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Judul terbaru');
      await tester.ensureVisible(fields.at(2));
      await tester.enterText(fields.at(2), 'Catatan terbaru');
      await tester.ensureVisible(find.text('Simpan kegiatan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan kegiatan'));
      await tester.pumpAndSettle();
      expect(c.saved?.title, 'Judul terbaru');
      expect(c.saved?.notes, 'Catatan terbaru');
      expect(c.saved?.id, 7);
      expect(c.saved?.zone, 'Asia/Makassar');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
