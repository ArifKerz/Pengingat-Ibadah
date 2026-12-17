import '../../core/time/app_clock.dart';

import 'package:dio/dio.dart';

import '../../core/database/app_database.dart';
import 'prayer_models.dart';

class ApiException implements Exception {
  const ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class PrayerApi {
  PrayerApi({Dio? dio})
    : dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://api.aladhan.com/v1',
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 15),
            ),
          );
  final Dio dio;
  Future<List<PrayerDay>> month(City city, int year, int month) async {
    try {
      final response = await dio.get<dynamic>(
        '/calendar/$year/$month',
        queryParameters: {
          'latitude': city.latitude,
          'longitude': city.longitude,
          'method': 20,
        },
      );
      final json = response.data;
      if (json is! Map || json['code'] != 200 || json['data'] is! List) {
        throw const FormatException('Respons jadwal tidak dikenali.');
      }
      final fetched = AppClock.now().toUtc();
      final days = (json['data'] as List).map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Jadwal tidak valid.');
        }
        return PrayerDay.fromApi(item, city, fetched);
      }).toList();
      final expected = DateTime(year, month + 1, 0).day;
      final keys = days.map((d) => d.localDate).toSet();
      if (days.length != expected ||
          keys.length != expected ||
          days.any(
            (d) => !d.localDate.startsWith(
              '$year-${month.toString().padLeft(2, '0')}-',
            ),
          )) {
        throw const FormatException('Kalender bulanan tidak lengkap.');
      }
      return days;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 429) {
        throw const ApiException('Terlalu banyak permintaan. Coba lagi nanti.');
      }
      if (code == 400) {
        throw const ApiException(
          'Wilayah atau tanggal permintaan tidak valid.',
        );
      }
      if (code == 401 || code == 403) {
        throw const ApiException('Akses layanan jadwal ditolak.');
      }
      if (code == 404) {
        throw const ApiException('Layanan jadwal tidak ditemukan.');
      }
      if (code != null && code >= 500) {
        throw const ApiException('Layanan jadwal sedang bermasalah.');
      }
      if ({
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.transformTimeout,
      }.contains(e.type)) {
        throw const ApiException('Server belum merespons. Coba lagi.');
      }
      if (e.type == DioExceptionType.badCertificate) {
        throw const ApiException('Sertifikat layanan tidak valid.');
      }
      throw const ApiException(
        'Gagal terhubung ke layanan. Periksa koneksi lalu coba lagi.',
      );
    } on FormatException {
      throw const ApiException(
        'Format jadwal dari layanan tidak valid. Data lama tetap disimpan.',
      );
    } on TypeError {
      throw const ApiException('Struktur jadwal dari layanan tidak sesuai.');
    }
  }
}

class PrayerRepository {
  PrayerRepository(this.database, {PrayerApi? api}) : api = api ?? PrayerApi();
  final AppDatabase database;
  final PrayerApi api;

  Future<List<PrayerDay>> cached(City city) {
    final now = city.now();
    return database.prayerDays(
      city,
      dateKey(now),
      dateKey(now.add(const Duration(days: 7))),
    );
  }

  Future<PrayerLoad> load(City city, {bool refresh = false}) async {
    final now = city.now();
    final cache = await cached(city);
    final fresh =
        cache.isNotEmpty &&
        AppClock.now().toUtc().difference(cache.first.fetchedAt) <
            const Duration(hours: 12);
    final needed = List.generate(8, (i) => dateKey(now.add(Duration(days: i))));
    if (!refresh &&
        fresh &&
        needed.every((key) => cache.any((d) => d.localDate == key))) {
      return PrayerLoad(cache, fromCache: true);
    }
    String? warning;
    try {
      // Download all required months before committing, so partial failures preserve cache.
      final end = now.add(const Duration(days: 7));
      final days = await api.month(city, now.year, now.month);
      if (now.year != end.year || now.month != end.month) {
        days.addAll(await api.month(city, end.year, end.month));
      }
      await database.savePrayerDays(days);
    } on ApiException catch (e) {
      warning = e.message;
    }
    final result = await cached(city);
    return PrayerLoad(result, warning: warning, fromCache: warning != null);
  }
}
