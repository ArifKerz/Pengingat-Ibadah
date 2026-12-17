import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'activity.dart';

class ActivityApiException implements Exception {
  const ActivityApiException(this.message, {this.connectionLost = false});
  final String message;
  final bool connectionLost;

  @override
  String toString() => message;
}

abstract interface class ActivityApiClient {
  String get baseUrl;
  Future<List<Activity>> listActivities();
  Future<Activity> saveActivity(Activity activity);
  Future<void> deleteActivity(int serverId);
}

class DioActivityApi implements ActivityApiClient {
  DioActivityApi({Dio? dio, String? baseUrl})
    : baseUrl = _normalize(baseUrl ?? ActivityApiConfig.baseUrl),
      _dio = dio ?? Dio() {
    _dio.options = BaseOptions(
      baseUrl: this.baseUrl,
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 5),
      sendTimeout: const Duration(seconds: 5),
      headers: const {'Accept': 'application/json'},
    );
  }

  @override
  final String baseUrl;
  final Dio _dio;

  static String _normalize(String value) =>
      '${value.replaceFirst(RegExp(r'/+$'), '')}/';

  static ActivityApiException _failure(Object error) {
    if (error is DioException) {
      final response = error.response?.data;
      if (response is Map && response['error'] is Map) {
        final message = (response['error'] as Map)['message'];
        if (message is String && message.isNotEmpty) {
          return ActivityApiException(message);
        }
      }
      if (error.response != null) {
        return ActivityApiException(
          'Server agenda membalas dengan HTTP ${error.response!.statusCode}.',
          connectionLost: error.response!.statusCode! >= 500,
        );
      }
      return const ActivityApiException(
        'Server agenda belum dapat dihubungi. Periksa XAMPP, alamat IP, dan jaringan.',
        connectionLost: true,
      );
    }
    return const ActivityApiException(
      'Balasan server agenda tidak dapat dibaca. Periksa versi API yang dipasang.',
      connectionLost: true,
    );
  }

  Map<String, dynamic> _payload(Object? value) {
    if (value is Map<String, dynamic> && value['data'] is Map<String, dynamic>) {
      return value['data'] as Map<String, dynamic>;
    }
    throw const FormatException('Format JSON API tidak sesuai.');
  }

  @override
  Future<List<Activity>> listActivities() async {
    try {
      final response = await _dio.get<Object?>('activities');
      final body = response.data;
      if (body is! Map || body['data'] is! List) {
        throw const FormatException('Format daftar kegiatan tidak sesuai.');
      }
      return (body['data'] as List)
          .map(
            (item) => Activity.fromApiJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
    } catch (error) {
      if (error is ActivityApiException) rethrow;
      throw _failure(error);
    }
  }

  @override
  Future<Activity> saveActivity(Activity activity) async {
    try {
      final response = activity.serverId == null
          ? await _dio.post<Object?>(
              'activities',
              data: activity.toApiJson(),
            )
          : await _dio.put<Object?>(
              'activities/${activity.serverId}',
              data: activity.toApiJson(),
            );
      return Activity.fromApiJson(_payload(response.data));
    } catch (error) {
      if (error is ActivityApiException) rethrow;
      throw _failure(error);
    }
  }

  @override
  Future<void> deleteActivity(int serverId) async {
    try {
      await _dio.delete<Object?>('activities/$serverId');
    } catch (error) {
      if (error is ActivityApiException) rethrow;
      throw _failure(error);
    }
  }
}

class ActivityApiConfig {
  ActivityApiConfig._();

  static const String _configured = String.fromEnvironment(
    'ACTIVITY_API_BASE_URL',
  );

  static String get baseUrl {
    if (_configured.trim().isNotEmpty) return _configured.trim();
    return kIsWeb
        ? 'http://localhost/pengingat-api/api'
        : 'http://10.0.2.2/pengingat-api/api';
  }
}
