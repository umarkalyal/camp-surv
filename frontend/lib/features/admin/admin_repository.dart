import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) => AdminRepository(ref.read(apiClientProvider)));

class AdminRepository {
  AdminRepository(this._api);
  final ApiClient _api;

  Future<List<Map<String, dynamic>>> listUsers({String? search}) => guard(() async {
        final res = await _api.dio.get('/api/auth/users/', queryParameters: {if (search != null && search.isNotEmpty) 'search': search});
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });

  Future<Map<String, dynamic>> patchUser(int id, Map<String, dynamic> body) => guard(() async {
        final res = await _api.dio.patch('/api/auth/users/$id/', data: body);
        return Map<String, dynamic>.from(res.data as Map);
      });

  Future<List<Map<String, dynamic>>> listRoles() => guard(() async {
        final res = await _api.dio.get('/api/auth/roles/');
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });

  Future<Map<String, dynamic>> assignRole(int userId, String roleCode) => guard(() async {
        final res = await _api.dio.post('/api/auth/users/$userId/roles/', data: {'role_code': roleCode});
        return Map<String, dynamic>.from(res.data as Map);
      });

  Future<List<Map<String, dynamic>>> listAuditLogs() => guard(() async {
        final res = await _api.dio.get('/api/audit-logs/');
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });

  Future<List<Map<String, dynamic>>> listZones() => guard(() async {
        final res = await _api.dio.get('/api/zones/');
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });

  Future<void> createZone(Map<String, dynamic> body) => guard(() async { await _api.dio.post('/api/zones/', data: body); });
  Future<void> deleteZone(int id) => guard(() async { await _api.dio.delete('/api/zones/$id/'); });

  Future<List<Map<String, dynamic>>> listSettings() => guard(() async {
        final res = await _api.dio.get('/api/detection-settings/');
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });

  Future<void> createSetting(Map<String, dynamic> body) => guard(() async { await _api.dio.post('/api/detection-settings/', data: body); });
  Future<void> updateSetting(int id, Map<String, dynamic> body) => guard(() async { await _api.dio.patch('/api/detection-settings/$id/', data: body); });
}
