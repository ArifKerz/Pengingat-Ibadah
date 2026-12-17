import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/database/app_database.dart';
import '../core/notifications/android_audio_demo.dart';
import '../core/notifications/notification_service.dart';
import '../core/notifications/reminder_scheduler.dart';
import '../features/agenda/activity.dart';
import '../features/agenda/activity_api.dart';
import '../features/prayer/prayer_models.dart';
import '../features/prayer/prayer_repository.dart';
import '../features/settings/app_settings.dart';

class AppController extends GetxController {
  AppController(
    this.database,
    this.repository,
    this.notifications,
    this.scheduler, {
    this.activityApi,
  });
  final AppDatabase database;
  final PrayerRepository repository;
  final NotificationService notifications;
  final ReminderScheduler scheduler;
  final ActivityApiClient? activityApi;
  final audioDemo = AndroidAudioDemo();
  AppSettings settings = const AppSettings();
  List<Activity> activities = [];
  bool activityApiAvailable = false;
  String? activityApiError;
  PrayerLoad prayerData = const PrayerLoad([]);
  late Future<PrayerLoad> prayerFuture;
  NotificationAccess access = const NotificationAccess(
    allowed: false,
    exact: false,
  );
  ThemeMode themeMode = ThemeMode.light;
  bool setupCompleted = false;
  String? systemWarning;
  int scheduledCount = 0;
  int failedCount = 0;
  String? lastBackground;
  String? backgroundError;
  int tab = 0;
  int _requestGeneration = 0;
  City get city => settings.city;

  Future<void> initialize({bool loadActivityServer = true}) async {
    settings = await database.settings();
    activities = await database.activities();
    final prefs = await SharedPreferences.getInstance();
    themeMode = (prefs.getBool('dark') ?? true)
        ? ThemeMode.dark
        : ThemeMode.light;
    setupCompleted =
        await database.value('notification_setup_completed') == 'true';
    prayerData = PrayerLoad(await repository.cached(city), fromCache: true);
    prayerFuture = Future.value(prayerData);
    await refreshAccess();
    if (loadActivityServer) await reschedule();
    if (loadActivityServer && activityApi != null) {
      await refreshActivityServer();
    }
    if (loadActivityServer && settings.onboarded) reloadPrayer();
  }

  /// Runs work that may need network access after the first frame is visible.
  Future<void> initializeDeferred() async {
    if (activityApi != null) {
      await refreshActivityServer();
      if (!activityApiAvailable) await reschedule();
    } else {
      await reschedule();
    }
    if (settings.onboarded) reloadPrayer();
  }

  Future<void> refreshActivityServer() async {
    final api = activityApi;
    if (api == null) return;
    try {
      final remote = await api.listActivities();
      await database.exclusive(() async {
        activities = await database.reconcileRemoteActivities(remote);
      });
      activityApiAvailable = true;
      activityApiError = null;
      await reschedule();
    } on ActivityApiException catch (error) {
      activities = await database.activities();
      activityApiAvailable = false;
      activityApiError = error.message;
    } catch (_) {
      activities = await database.activities();
      activityApiAvailable = false;
      activityApiError = 'Balasan server agenda belum dapat diproses.';
    }
    update();
  }

  void navigate(int index) {
    tab = index;
    update();
  }

  Future<void> completeSetup() async {
    await database.setValue('notification_setup_completed', 'true');
    setupCompleted = true;
    update();
  }

  Future<void> reopenSetup() async {
    await database.setValue('notification_setup_completed', 'false');
    setupCompleted = false;
    update();
  }

  void reloadPrayer({bool refresh = false}) {
    final generation = ++_requestGeneration;
    final requestedCity = city;
    prayerFuture = repository.load(requestedCity, refresh: refresh).then((
      result,
    ) async {
      if (generation != _requestGeneration) return result;
      prayerData = result;
      await reschedule();
      update();
      return result;
    });
    // FutureBuilder observes failures; avoid an unhandled future if its screen is unmounted.
    prayerFuture.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    update();
  }

  Future<void> refreshAccess() async {
    try {
      access = await notifications.access();
    } catch (_) {
      systemWarning = 'Status izin notifikasi belum dapat dibaca.';
    }
    final jobs = await database.db.query(
      'notification_jobs',
      where: 'desired = 1',
    );
    scheduledCount = jobs
        .where((j) => j['applied'] == 'exact' || j['applied'] == 'inexact')
        .length;
    failedCount = jobs
        .where((j) => j['applied'] == 'error' || j['applied'] == 'blocked')
        .length;
    lastBackground = await database.value('last_background');
    backgroundError = await database.value('background_error');
    update();
  }

  Future<void> reschedule() async {
    if (kIsWeb) {
      // Web keeps agenda data; it does not register Android notification jobs.
      await refreshAccess();
      return;
    }
    try {
      await scheduler.reconcile();
      systemWarning = null;
    } catch (_) {
      systemWarning =
          'Sebagian pengingat belum aktif. Coba jadwalkan ulang di Pengaturan.';
    }
    await refreshAccess();
  }

  Future<void> saveSettings(AppSettings value, {bool fetch = false}) async {
    await database.exclusive(() async {
      await database.saveSettings(value);
    });
    final oldCity = settings.cityId;
    settings = value;
    if (oldCity != value.cityId) {
      ++_requestGeneration;
      prayerData = PrayerLoad(await repository.cached(city), fromCache: true);
      prayerFuture = Future.value(prayerData);
    }
    await reschedule();
    if (fetch || oldCity != value.cityId) reloadPrayer(refresh: true);
    update();
  }

  Future<void> saveActivity(Activity value) async {
    final api = activityApi;
    if (value.serverId != null) {
      if (api == null || !activityApiAvailable) {
        throw const ActivityApiException(
          'Kegiatan dari server perlu koneksi untuk diubah. Sambungkan server lalu coba lagi.',
        );
      }
      final saved = await _saveRemote(api, value);
      await database.exclusive(() async {
        await database.cacheRemoteActivity(saved);
      });
    } else if (value.id == null &&
        value.category != 'Ibadah pribadi' &&
        api != null &&
        activityApiAvailable) {
      final saved = await _saveRemote(api, value);
      await database.exclusive(() async {
        await database.cacheRemoteActivity(saved);
      });
    } else {
      await database.exclusive(() async {
        await database.saveActivity(value);
      });
    }
    activities = await database.activities();
    await reschedule();
    update();
  }

  Future<void> deleteActivity(int id) async {
    final existing = await database.activity(id);
    final serverId = existing?.serverId;
    if (serverId != null) {
      final api = activityApi;
      if (api == null || !activityApiAvailable) {
        throw const ActivityApiException(
          'Kegiatan dari server perlu koneksi untuk dihapus. Sambungkan server lalu coba lagi.',
        );
      }
      try {
        await api.deleteActivity(serverId);
      } on ActivityApiException catch (error) {
        _recordApiFailure(error);
        rethrow;
      }
    }
    await database.exclusive(() async {
      await database.deleteActivity(id);
    });
    activities = await database.activities();
    await reschedule();
    update();
  }

  Future<void> acknowledgeActivityReminders(int activityId) async {
    await scheduler.acknowledgeActivityReminders(activityId);
    await refreshAccess();
  }

  Future<Activity> _saveRemote(ActivityApiClient api, Activity value) async {
    try {
      return await api.saveActivity(value);
    } on ActivityApiException catch (error) {
      _recordApiFailure(error);
      rethrow;
    }
  }

  void _recordApiFailure(ActivityApiException error) {
    if (!error.connectionLost) return;
    activityApiAvailable = false;
    activityApiError = error.message;
    update();
  }

  Future<void> setDark(bool enabled) async {
    await (await SharedPreferences.getInstance()).setBool('dark', enabled);
    themeMode = enabled ? ThemeMode.dark : ThemeMode.light;
    update();
  }

  Future<void> resume() async {
    activities = await database.activities();
    if (activityApi != null) {
      await refreshActivityServer();
    } else {
      await reschedule();
    }
    if (settings.onboarded) reloadPrayer();
    update();
  }
}
