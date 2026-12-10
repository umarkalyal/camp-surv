import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';
import 'incident_models.dart';

final incidentsRepositoryProvider = Provider<IncidentsRepository>(
  (ref) => IncidentsRepository(ref.read(apiClientProvider)),
);

class IncidentsRepository {
  IncidentsRepository(this._api);
  final ApiClient _api;

  Future<List<IncidentItem>> list({
    String? type,
    String? status,
    String? severity,
    int? cameraId,
    String? search,
  }) =>
      guard(() async {
        final res = await _api.dio.get('/api/incidents/', queryParameters: {
          if (type != null && type.isNotEmpty) 'type': type,
          if (status != null && status.isNotEmpty) 'status': status,
          if (severity != null && severity.isNotEmpty) 'severity': severity,
          if (cameraId != null) 'camera': cameraId.toString(),
          if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        });
        final data = res.data;
        final results = data is Map<String, dynamic> ? (data['results'] as List) : (data as List);
        return results.map((e) => IncidentItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      });

  Future<IncidentItem> getById(int id) => guard(() async {
        final res = await _api.dio.get('/api/incidents/$id/');
        return IncidentItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<IncidentItem> create({
    required int cameraId,
    required String type,
    required String severity,
    required String description,
    double? confidence,
    String? occurredAtIso,
    PlatformFile? snapshot,
    PlatformFile? clip,
  }) =>
      guard(() async {
        final form = FormData.fromMap({
          'camera': cameraId,
          'type': type,
          'severity': severity,
          'description': description,
          if (confidence != null) 'confidence': confidence,
          if (occurredAtIso != null && occurredAtIso.isNotEmpty) 'occurred_at': occurredAtIso,
          if (snapshot != null) 'snapshot': await _toMultipart(snapshot),
          if (clip != null) 'clip': await _toMultipart(clip),
        });
        final res = await _api.dio.post(
          '/api/incidents/',
          data: form,
          options: Options(contentType: 'multipart/form-data'),
        );
        return IncidentItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<IncidentItem> acknowledge(int id) => guard(() async {
        final res = await _api.dio.post('/api/incidents/$id/acknowledge/');
        return IncidentItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<IncidentItem> resolve(int id, {required bool falsePositive, String note = ''}) => guard(() async {
        final res = await _api.dio.post('/api/incidents/$id/resolve/', data: {
          'false_positive': falsePositive,
          'note': note,
        });
        return IncidentItem.fromJson(Map<String, dynamic>.from(res.data as Map));
      });

  Future<MultipartFile> _toMultipart(PlatformFile file) async {
    if (file.bytes != null) return MultipartFile.fromBytes(file.bytes!, filename: file.name);
    if (file.path != null) return MultipartFile.fromFile(file.path!, filename: file.name);
    throw ApiException('Could not read selected file.');
  }
}
