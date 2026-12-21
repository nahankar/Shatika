import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/auth_controller.dart';
import 'config.dart';
import 'token_storage.dart';

/// Error with a user-presentable message extracted from the backend's
/// `{ success: false, message }` envelope.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

ApiException toApiException(Object error) {
  if (error is ApiException) return error;
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) {
      return ApiException(data['message'] as String,
          statusCode: error.response?.statusCode);
    }
    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout) {
      return ApiException('Cannot reach the server. Check your connection.');
    }
    return ApiException(error.message ?? 'Request failed',
        statusCode: error.response?.statusCode);
  }
  return ApiException(error.toString());
}

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(BaseOptions(
    baseUrl: Env.apiUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    headers: {'Accept': 'application/json'},
  ));

  final storage = ref.read(tokenStorageProvider);

  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) async {
      final token = await storage.read();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    },
    onError: (error, handler) async {
      final isAuthCall = error.requestOptions.path.startsWith('/auth/');
      if (error.response?.statusCode == 401 && !isAuthCall) {
        // Token expired/invalid: drop session; router redirects to login.
        await ref.read(authControllerProvider.notifier).sessionExpired();
      }
      handler.next(error);
    },
  ));
  return dio;
});
