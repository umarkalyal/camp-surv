import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import '../../core/token_storage.dart';
import 'auth_models.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) =>
    AuthRepository(ref.read(apiClientProvider), ref.read(tokenStorageProvider)));

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  static final _public = Options(extra: {'auth': false});

  Future<AppUser> login(String username, String password) => guard(() async {
        final res = await _api.dio.post('/api/auth/login/',
            data: {'username': username, 'password': password},
            options: _public);
        await _tokens.save(
            access: res.data['access'] as String,
            refresh: res.data['refresh'] as String);
        return AppUser.fromJson(res.data['user'] as Map<String, dynamic>);
      });

  Future<AppUser> register({
    required String username,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    String? phoneNumber,
  }) =>
      guard(() async {
        final body = <String, dynamic>{
          'username': username,
          'email': email,
          'password': password,
          'first_name': firstName,
          'last_name': lastName,
          if (phoneNumber != null && phoneNumber.isNotEmpty)
            'phone_number': phoneNumber,
        };
        final res = await _api.dio
            .post('/api/auth/register/', data: body, options: _public);
        await _tokens.save(
            access: res.data['access'] as String,
            refresh: res.data['refresh'] as String);
        return AppUser.fromJson(res.data['user'] as Map<String, dynamic>);
      });

  Future<AppUser?> restoreSession() async {
    if (await _tokens.access == null && await _tokens.refresh == null) {
      return null;
    }
    try {
      final res = await _api.dio.get('/api/auth/me/');
      return AppUser.fromJson(res.data as Map<String, dynamic>);
    } on DioException {
      return null;
    }
  }

  Future<void> logout() async {
    try {
      final r = await _tokens.refresh;
      if (r != null) {
        await _api.dio.post('/api/auth/logout/', data: {'refresh': r});
      }
    } catch (_) {
      // Local logout should still succeed.
    } finally {
      await _tokens.clear();
    }
  }

  Future<void> requestReset(String email) => guard(() async {
        await _api.dio.post('/api/auth/password/reset/',
            data: {'email': email}, options: _public);
      });

  Future<void> confirmReset(String uid, String token, String newPassword) =>
      guard(() async {
        await _api.dio.post('/api/auth/password/reset/confirm/',
            data: {'uid': uid, 'token': token, 'new_password': newPassword},
            options: _public);
      });
}
