import '../../core/time/app_clock.dart';

import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

enum Prayer {
  fajr('Subuh', 'Fajr'),
  dhuhr('Zuhur', 'Dhuhr'),
  asr('Asar', 'Asr'),
  maghrib('Magrib', 'Maghrib'),
  isha('Isya', 'Isha');

  const Prayer(this.label, this.apiKey);
  final String label;
  final String apiKey;
}

class City {
  const City(this.id, this.name, this.latitude, this.longitude, this.zone);
  final String id, name, zone;
  final double latitude, longitude;
  static const supported = [
    City('banjarmasin', 'Banjarmasin', -3.3186, 114.5944, 'Asia/Makassar'),
    City('jakarta', 'Jakarta', -6.2088, 106.8456, 'Asia/Jakarta'),
    City('bandung', 'Bandung', -6.9175, 107.6191, 'Asia/Jakarta'),
    City('surabaya', 'Surabaya', -7.2575, 112.7521, 'Asia/Jakarta'),
    City('makassar', 'Makassar', -5.1477, 119.4327, 'Asia/Makassar'),
  ];
  static City byId(String id) =>
      supported.firstWhere((c) => c.id == id, orElse: () => supported.first);
  tz.Location get location => tz.getLocation(zone);
  String get zoneLabel => zone == 'Asia/Jakarta' ? 'WIB' : 'WITA';
  tz.TZDateTime now([DateTime? clock]) =>
      tz.TZDateTime.from(clock ?? AppClock.now(), location);
}

String dateKey(DateTime value) => DateFormat('yyyy-MM-dd').format(value);
String clockLabel(DateTime value, City city) =>
    DateFormat('HH:mm').format(tz.TZDateTime.from(value, city.location));

class PrayerTime {
  const PrayerTime(this.prayer, this.at);
  final Prayer prayer;
  final DateTime at;
}

class PrayerDay {
  const PrayerDay({
    required this.cityId,
    required this.localDate,
    required this.zone,
    required this.fetchedAt,
    required this.times,
  });
  final String cityId, localDate, zone;
  final DateTime fetchedAt;
  final List<PrayerTime> times;

  factory PrayerDay.fromApi(
    Map<String, dynamic> json,
    City city,
    DateTime fetchedAt,
  ) {
    final date = json['date'];
    final meta = json['meta'];
    final timings = json['timings'];
    if (date is! Map ||
        date['gregorian'] is! Map ||
        meta is! Map ||
        timings is! Map) {
      throw const FormatException('Struktur jadwal tidak lengkap.');
    }
    if (meta['timezone'] != city.zone) {
      throw const FormatException('Zona waktu jadwal tidak sesuai wilayah.');
    }
    final rawDate = date['gregorian']['date'];
    if (rawDate is! String ||
        !RegExp(r'^\d{2}-\d{2}-\d{4}$').hasMatch(rawDate)) {
      throw const FormatException('Tanggal jadwal tidak valid.');
    }
    final parts = rawDate.split('-').map(int.parse).toList();
    final day = tz.TZDateTime(city.location, parts[2], parts[1], parts[0]);
    if (day.year != parts[2] || day.month != parts[1] || day.day != parts[0]) {
      throw const FormatException('Tanggal jadwal tidak valid.');
    }
    final times = Prayer.values.map((prayer) {
      final value = timings[prayer.apiKey];
      final match = value is String
          ? RegExp(r'^(\d{2}):(\d{2})(?:\s*\([^)]*\))?$')
                .firstMatch(value.trim())
          : null;
      if (match == null) {
        throw FormatException('Waktu ${prayer.label} tidak valid.');
      }
      final hour = int.parse(match[1]!);
      final minute = int.parse(match[2]!);
      if (hour > 23 || minute > 59) {
        throw const FormatException('Jam di luar rentang.');
      }
      final instant = tz.TZDateTime(
        city.location,
        day.year,
        day.month,
        day.day,
        hour,
        minute,
      );
      return PrayerTime(
        prayer,
        DateTime.fromMillisecondsSinceEpoch(
          instant.millisecondsSinceEpoch,
          isUtc: true,
        ),
      );
    }).toList();
    for (var i = 1; i < times.length; i++) {
      if (!times[i].at.isAfter(times[i - 1].at)) {
        throw const FormatException('Urutan waktu salat tidak valid.');
      }
    }
    return PrayerDay(
      cityId: city.id,
      localDate: dateKey(day),
      zone: city.zone,
      fetchedAt: fetchedAt,
      times: times,
    );
  }
}

class PrayerLoad {
  const PrayerLoad(this.days, {this.warning, this.fromCache = false});
  final List<PrayerDay> days;
  final String? warning;
  final bool fromCache;
}
