import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final alertsRepositoryProvider = Provider<AlertsRepository>((ref) => AlertsRepository(ref.read(apiClientProvider)));

class AlertsRepository {
  AlertsRepository(this._api);
  final ApiClient _api;

  Future<List<Map<String, dynamic>>> list({bool unreadOnly = false}) => guard(() async {
        final res = await _api.dio.get('/api/alerts/', queryParameters: {if (unreadOnly) 'unread': 'true'});
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });

  Future<void> markRead(int id) => guard(() async { await _api.dio.post('/api/alerts/$id/mark-read/'); });
  Future<void> markAllRead() => guard(() async { await _api.dio.post('/api/alerts/mark-all-read/'); });
}
