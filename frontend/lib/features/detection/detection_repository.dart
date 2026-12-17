import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api_client.dart';

final detectionRepositoryProvider = Provider<DetectionRepository>(
  (ref) => DetectionRepository(ref.read(apiClientProvider)),
);

class DetectionRepository {
  DetectionRepository(this._api);
  final ApiClient _api;

  Future<Map<String, dynamic>> detectFight(PlatformFile file) => guard(() async {
        MultipartFile multipart;
        if (file.bytes != null) {
          multipart = MultipartFile.fromBytes(file.bytes!, filename: file.name);
        } else if (file.path != null) {
          multipart = await MultipartFile.fromFile(file.path!, filename: file.name);
        } else {
          throw ApiException('Could not read selected file.');
        }

        final form = FormData.fromMap({
          'file': multipart,
          'media_type': _mediaTypeFor(file.name),
        });

        final res = await _api.dio.post(
          '/api/detection/fight/',
          data: form,
          options: Options(
            extra: {'auth': false},
            contentType: 'multipart/form-data',
            sendTimeout: const Duration(minutes: 2),
            receiveTimeout: const Duration(minutes: 2),
          ),
        );
        return Map<String, dynamic>.from(res.data as Map);
      });

  Future<Map<String, dynamic>> detectPerson(PlatformFile file, {double conf = 0.4}) => guard(() async {
        MultipartFile multipart;
        if (file.bytes != null) {
          multipart = MultipartFile.fromBytes(file.bytes!, filename: file.name);
        } else if (file.path != null) {
          multipart = await MultipartFile.fromFile(file.path!, filename: file.name);
        } else {
          throw ApiException('Could not read selected file.');
        }

        final form = FormData.fromMap({
          'file': multipart,
          'media_type': _mediaTypeFor(file.name),
          'conf': conf.toString(),
        });

        final res = await _api.dio.post(
          '/api/detection/person/',
          data: form,
          options: Options(
            extra: {'auth': false},
            contentType: 'multipart/form-data',
            sendTimeout: const Duration(minutes: 2),
            receiveTimeout: const Duration(minutes: 2),
          ),
        );
        return Map<String, dynamic>.from(res.data as Map);
      });

  Future<Map<String, dynamic>> classifyViolence(PlatformFile file) => guard(() async {
        MultipartFile multipart;
        if (file.bytes != null) {
          multipart = MultipartFile.fromBytes(file.bytes!, filename: file.name);
        } else if (file.path != null) {
          multipart = await MultipartFile.fromFile(file.path!, filename: file.name);
        } else {
          throw ApiException('Could not read selected file.');
        }

        final form = FormData.fromMap({
          'file': multipart,
          'media_type': _mediaTypeFor(file.name),
        });

        final res = await _api.dio.post(
          '/api/detection/violence/',
          data: form,
          options: Options(
            extra: {'auth': false},
            contentType: 'multipart/form-data',
            sendTimeout: const Duration(minutes: 2),
            receiveTimeout: const Duration(minutes: 2),
          ),
        );
        return Map<String, dynamic>.from(res.data as Map);
      });

  String _mediaTypeFor(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.mp4') ||
        lower.endsWith('.avi') ||
        lower.endsWith('.mov') ||
        lower.endsWith('.mkv') ||
        lower.endsWith('.webm')) {
      return 'video';
    }
    return 'image';
  }
}
