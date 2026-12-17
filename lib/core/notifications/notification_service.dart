import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'android_audio_demo.dart';

class NotificationAccess {
  const NotificationAccess({required this.allowed, required this.exact});
  final bool allowed, exact;
}

abstract class NotificationGateway {
  Future<NotificationAccess> access();
  Future<Set<int>> pendingIds();
  Future<void> schedule(
    int id,
    String title,
    String body,
    DateTime at,
    String payload,
    bool exact,
  );
  Future<void> cancel(int id);
}

class NotificationService implements NotificationGateway {
  final plugin = FlutterLocalNotificationsPlugin();
  void Function(String)? onTap;
  String? launchPayload;

  Future<void> initialize() async {
    if (kIsWeb) return;
    await plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null) onTap?.call(payload);
      },
    );
    await _createChannels();
    final details = await plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp == true) {
      launchPayload = details?.notificationResponse?.payload;
    }
  }

  AndroidFlutterLocalNotificationsPlugin get android => plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;
  @override
  Future<NotificationAccess> access() async {
    if (kIsWeb) {
      return const NotificationAccess(allowed: false, exact: false);
    }
    return NotificationAccess(
      allowed: await android.areNotificationsEnabled() ?? false,
      exact: await android.canScheduleExactNotifications() ?? false,
    );
  }

  Future<void> requestPermission() async {
    if (kIsWeb) return;
    await android.requestNotificationsPermission();
  }

  Future<void> requestExact() async {
    if (kIsWeb) return;
    await android.requestExactAlarmsPermission();
  }

  static const String activityChannel = 'activity_reminders_v2';
  static const String systemAlarmChannel = 'prayer_system_alarm_v2';

  Future<void> _createChannels() async {
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        'prayer_fajr_adhan_v2',
        'Adzan Subuh · Abdul Basit',
        description: 'Suara adzan Subuh',
        importance: Importance.max,
        sound: RawResourceAndroidNotificationSound('adhan_fajr'),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        'prayer_other_adhan_v2',
        'Adzan salat lain · Assem Bukhrare',
        description: 'Suara adzan Zuhur, Asar, Magrib, dan Isya',
        importance: Importance.max,
        sound: RawResourceAndroidNotificationSound('adhan_other'),
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        systemAlarmChannel,
        'Alarm bawaan HP',
        description: 'Suara alarm standar untuk pengingat salat',
        importance: Importance.max,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
    await android.createNotificationChannel(
      const AndroidNotificationChannel(
        activityChannel,
        'Pengingat kegiatan',
        description: 'Pengingat kegiatan masjid dan agenda pribadi',
        importance: Importance.high,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );
  }

  NotificationDetails _details(String channelId) => NotificationDetails(
    android: AndroidNotificationDetails(
      channelId,
      'Pengingat ibadah',
      channelDescription: 'Pengingat salat dan kegiatan yang Anda aktifkan',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      icon: 'ic_notification',
    ),
  );

  String _channelFor(String payload) {
    if (payload.startsWith('prayer:fajr')) {
      return 'prayer_fajr_adhan_v2';
    }
    if (payload.startsWith('prayer:')) {
      return 'prayer_other_adhan_v2';
    }
    return activityChannel;
  }

  @override
  Future<Set<int>> pendingIds() async {
    if (kIsWeb) return {};
    return (await plugin.pendingNotificationRequests())
        .map((n) => n.id)
        .toSet();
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
    if (kIsWeb) return;
    final scheduledAt = tz.TZDateTime.from(at, tz.UTC);
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final channel = _channelFor(payload);
    try {
      await plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledAt,
        _details(channel),
        payload: payload,
        androidScheduleMode: mode,
      );
    } catch (_) {
      if (!channel.startsWith('prayer_')) rethrow;
      // If Android rejects the bundled sound resource, retry through its
      // normal alarm sound channel instead of leaving the prayer reminder quiet.
      await plugin.zonedSchedule(
        id,
        title,
        body,
        scheduledAt,
        _details(systemAlarmChannel),
        payload: payload,
        androidScheduleMode: mode,
      );
    }
  }

  @override
  Future<void> cancel(int id) async {
    if (kIsWeb) return;
    await plugin.cancel(id);
  }

  Future<void> test() async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Notifikasi otomatis hanya tersedia di aplikasi Android.',
      );
    }
    if (!(await access()).allowed) {
      throw StateError('Izinkan notifikasi terlebih dahulu.');
    }
    await plugin.show(
      2000000000,
      'Pengingat sudah terhubung',
      'Ini notifikasi uji. Pengingat terjadwal menggunakan waktu yang Anda pilih.',
      _details(systemAlarmChannel),
      payload: 'prayer',
    );
  }

  Future<void> testSound(AlarmDemoSound sound) async {
    if (kIsWeb) {
      throw UnsupportedError('Demo suara tersedia di aplikasi Android.');
    }
    if (!(await access()).allowed) {
      throw StateError('Izinkan notifikasi terlebih dahulu.');
    }
    try {
      await plugin.show(
        2000000001,
        'Demo suara pengingat',
        sound.label,
        _details(sound.channelId),
        payload: 'prayer:fajr',
      );
    } catch (_) {
      if (sound == AlarmDemoSound.system) rethrow;
      await plugin.show(
        2000000001,
        'Demo suara pengingat',
        'Fallback: alarm bawaan HP',
        _details(systemAlarmChannel),
        payload: 'prayer:fajr',
      );
    }
  }

  Future<void> testScheduledSound(AlarmDemoSound sound) async {
    if (kIsWeb) {
      throw UnsupportedError('Demo suara tersedia di aplikasi Android.');
    }
    final access = await this.access();
    if (!access.allowed) {
      throw StateError('Izinkan notifikasi terlebih dahulu.');
    }
    final id = 2000000002;
    final at = tz.TZDateTime.from(
      DateTime.now().add(const Duration(minutes: 1)),
      tz.UTC,
    );
    final mode = access.exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    try {
      await plugin.zonedSchedule(
        id,
        'Uji pengingat salat',
        'Demo satu menit · ${sound.label}',
        at,
        _details(sound.channelId),
        payload: 'demo',
        androidScheduleMode: mode,
      );
    } catch (_) {
      if (sound == AlarmDemoSound.system) rethrow;
      await plugin.zonedSchedule(
        id,
        'Uji pengingat salat',
        'Demo satu menit · alarm bawaan HP',
        at,
        _details(systemAlarmChannel),
        payload: 'demo',
        androidScheduleMode: mode,
      );
    }
  }
}
