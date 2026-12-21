import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/token_storage.dart';
import 'auth_models.dart';
import 'auth_repository.dart';

/// Session state: AsyncData(null) = signed out, AsyncData(user) = signed in.
class AuthController extends AsyncNotifier<AppUser?> {
  @override
  Future<AppUser?> build() async {
    final storage = ref.read(tokenStorageProvider);
    final token = await storage.read();
    if (token == null || token.isEmpty) return null;
    try {
      return await ref.read(authRepositoryProvider).me();
    } on ApiException catch (e) {
      // Only drop the token when the server says it is invalid; keep it on
      // transient network errors so the user stays signed in offline.
      if (e.statusCode == 401 || e.statusCode == 404) {
        await storage.clear();
        return null;
      }
      rethrow;
    }
  }

  Future<void> login(String email, String password) =>
      _authenticate(() => ref.read(authRepositoryProvider).login(email, password));

  Future<void> register(String name, String email, String password) =>
      _authenticate(
          () => ref.read(authRepositoryProvider).register(name, email, password));

  Future<void> _authenticate(Future<AuthResult> Function() call) async {
    final result = await call(); // throws ApiException to the caller (form UI)
    await ref.read(tokenStorageProvider).write(result.token);
    state = AsyncData(result.user);
  }

  Future<void> logout() async {
    await ref.read(tokenStorageProvider).clear();
    state = const AsyncData(null);
  }

  /// Called by the HTTP layer on a 401 from a protected endpoint.
  Future<void> sessionExpired() async {
    if (state.value == null) return;
    await logout();
  }
}

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AppUser?>(AuthController.new);
