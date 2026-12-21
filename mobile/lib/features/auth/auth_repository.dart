import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'auth_models.dart';

class AuthResult {
  AuthResult(this.token, this.user);
  final String token;
  final AppUser user;
}

class AuthRepository {
  AuthRepository(this._dio);
  final Dio _dio;

  /// POST /auth/login -> { success, token, user }
  Future<AuthResult> login(String email, String password) async {
    try {
      final res = await _dio
          .post('/auth/login', data: {'email': email, 'password': password});
      return _parse(res.data as Map<String, dynamic>);
    } catch (e) {
      throw toApiException(e);
    }
  }

  /// POST /auth/register -> { success, data: { token, user } }
  /// (note: different envelope from login; _parse handles both)
  Future<AuthResult> register(String name, String email, String password) async {
    try {
      final res = await _dio.post('/auth/register',
          data: {'name': name, 'email': email, 'password': password});
      return _parse(res.data as Map<String, dynamic>);
    } catch (e) {
      throw toApiException(e);
    }
  }

  /// GET /auth/me -> { success, data: user }
  Future<AppUser> me() async {
    try {
      final res = await _dio.get('/auth/me');
      return AppUser.fromJson(
          (res.data as Map<String, dynamic>)['data'] as Map<String, dynamic>);
    } catch (e) {
      throw toApiException(e);
    }
  }

  AuthResult _parse(Map<String, dynamic> body) {
    final root = (body['data'] is Map<String, dynamic>)
        ? body['data'] as Map<String, dynamic>
        : body;
    return AuthResult(
      root['token'] as String,
      AppUser.fromJson(root['user'] as Map<String, dynamic>),
    );
  }
}

final authRepositoryProvider =
    Provider<AuthRepository>((ref) => AuthRepository(ref.watch(dioProvider)));
