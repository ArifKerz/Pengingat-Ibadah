import '../prayer/prayer_models.dart';

class AppSettings {
  const AppSettings({
    this.cityId = 'banjarmasin',
    this.onboarded = false,
    this.prayerReminders = const {},
    this.offsetMinutes = 5,
    this.activityRepeatMinutes = 0,
  });
  final String cityId;
  final bool onboarded;
  final Set<String> prayerReminders;
  final int offsetMinutes;
  final int activityRepeatMinutes;
  City get city => City.byId(cityId);
  bool enabled(Prayer prayer) => prayerReminders.contains(prayer.name);
  Map<String, Object?> toJson() => {
    'city': cityId,
    'onboarded': onboarded,
    'prayers': prayerReminders.toList(),
    'offset': offsetMinutes,
    'activityRepeatMinutes': activityRepeatMinutes,
  };
  factory AppSettings.fromJson(Map<String, dynamic> value) => AppSettings(
    cityId: value['city'] as String? ?? 'banjarmasin',
    onboarded: value['onboarded'] == true,
    prayerReminders: (value['prayers'] as List? ?? []).cast<String>().toSet(),
    offsetMinutes: value['offset'] as int? ?? 5,
    activityRepeatMinutes: value['activityRepeatMinutes'] as int? ?? 0,
  );
  AppSettings copyWith({
    String? cityId,
    bool? onboarded,
    Set<String>? prayerReminders,
    int? offsetMinutes,
    int? activityRepeatMinutes,
  }) => AppSettings(
    cityId: cityId ?? this.cityId,
    onboarded: onboarded ?? this.onboarded,
    prayerReminders: prayerReminders ?? this.prayerReminders,
    offsetMinutes: offsetMinutes ?? this.offsetMinutes,
    activityRepeatMinutes: activityRepeatMinutes ?? this.activityRepeatMinutes,
  );
}
