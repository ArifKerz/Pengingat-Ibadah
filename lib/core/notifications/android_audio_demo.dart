import 'package:flutter/services.dart';

enum AlarmDemoSound { fajr, other, system }

extension AlarmDemoSoundInfo on AlarmDemoSound {
  String get label => switch (this) {
    AlarmDemoSound.fajr => 'Adzan Subuh · Abdul Basit',
    AlarmDemoSound.other => 'Adzan salat lain · Assem Bukhrare',
    AlarmDemoSound.system => 'Alarm bawaan HP',
  };

  String get resourceName => switch (this) {
    AlarmDemoSound.fajr => 'adhan_fajr',
    AlarmDemoSound.other => 'adhan_other',
    AlarmDemoSound.system => 'system_alarm',
  };

  String get channelId => switch (this) {
    AlarmDemoSound.fajr => 'prayer_fajr_adhan_v2',
    AlarmDemoSound.other => 'prayer_other_adhan_v2',
    AlarmDemoSound.system => 'prayer_system_alarm_v2',
  };
}

/// Android-only foreground audio preview helpers.
class AndroidAudioDemo {
  static const _channel = MethodChannel('ruang_ibadah/android_audio');

  Future<void> play(AlarmDemoSound sound) async {
    await _channel.invokeMethod<void>('playPreview', {
      'sound': sound.resourceName,
    });
  }

  Future<void> stop() => _channel.invokeMethod<void>('stopPreview');

  Future<void> openNotificationSettings(String channelId) => _channel
      .invokeMethod<void>('openNotificationSettings', {'channelId': channelId});

}
