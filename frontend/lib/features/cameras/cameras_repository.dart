import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'camera_models.dart';

final camerasRepositoryProvider = Provider<CamerasRepository>(
  (ref) => CamerasRepository(ref.read(apiClientProvider)),
);

class CamerasRepository {
  CamerasRepository(this._api);
  final ApiClient _api;

  Future<List<CameraItem>> list({
    String? search,
    String? status,
    bool? isActive,
  }) =>
      guard(() async {
        final res = await _api.dio.get('/api/cameras/', queryParameters: {
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
          if (status != null && status.isNotEmpty) 'status': status,
          if (isActive != null) 'is_active': isActive.toString(),
        });
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results
            .map((e) => CameraItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      });

  Future<CameraItem> getById(int id) => guard(() async {
        final res = await _api.dio.get('/api/cameras/$id/');
        return CameraItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<CameraItem> create(Map<String, dynamic> body) => guard(() async {
        final res = await _api.dio.post('/api/cameras/', data: body);
        return CameraItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<CameraItem> update(int id, Map<String, dynamic> body) => guard(() async {
        final res = await _api.dio.patch('/api/cameras/$id/', data: body);
        return CameraItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<void> delete(int id) => guard(() async {
        try {
          await _api.dio.delete('/api/cameras/$id/');
        } on DioException catch (e) {
          // Backend may return 409 with deactivation message when camera has incidents.
          if (e.response?.statusCode == 409) {
            final data = e.response?.data;
            if (data is Map && data['error'] is Map) {
              final msg = (data['error']['message'] ?? 'Camera was deactivated.').toString();
              throw ApiException(msg, statusCode: 409, details: data['error']['details']);
            }
          }
          rethrow;
        }
      });

  Future<CameraItem> setStatus(int id, String status) => guard(() async {
        final res = await _api.dio.post('/api/cameras/$id/set-status/', data: {'status': status});
        return CameraItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<Map<String, dynamic>> summary() => guard(() async {
        final res = await _api.dio.get('/api/cameras/summary/');
        return Map<String, dynamic>.from(res.data as Map);
      });
}
