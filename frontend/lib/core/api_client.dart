import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config.dart';
import 'token_storage.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.details});

  final String message;
  final int? statusCode;
  final dynamic details;

  @override
  String toString() => message;
}

String _flatten(dynamic d) {
  if (d is Map) {
    return d.entries.map((e) => '${e.key}: ${_flatten(e.value)}').join('\n');
  }
  if (d is List) return d.map(_flatten).join(' ');
  return d?.toString() ?? '';
}

ApiException mapError(DioException e) {
  final res = e.response;
  if (res == null) {
    return ApiException('Cannot reach the server. Check your connection.');
  }
  final status = res.statusCode;
  if (status == 429) {
    return ApiException('Too many attempts. Wait a minute and try again.',
        statusCode: status);
  }
  var message = 'Something went wrong ($status).';
  dynamic details;
  final data = res.data;
  if (data is Map && data['error'] is Map) {
    final err = data['error'] as Map;
    message = (err['message'] ?? message).toString();
    details = err['details'];
    if (status == 400 && details != null) {
      final flat = _flatten(details);
      if (flat.isNotEmpty) message = flat;
    }
  }
  return ApiException(message, statusCode: status, details: details);
}

Future<T> guard<T>(Future<T> Function() run) async {
  try {
    return await run();
  } on DioException catch (e) {
    throw mapError(e);
  }
}

final apiClientProvider =
    Provider<ApiClient>((ref) => ApiClient(ref.read(tokenStorageProvider)));

class ApiClient {
  ApiClient(this._tokens) {
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.apiBase,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      headers: {'Accept': 'application/json'},
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        if (options.extra['auth'] != false) {
          final token = await _tokens.access;
          if (token != null) options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (e, handler) async {
        final req = e.requestOptions;
        final is401 = e.response?.statusCode == 401;
        final retried = req.extra['retried'] == true;
        final skip = req.extra['auth'] == false;
        if (is401 && !retried && !skip && await _refresh()) {
          req.extra['retried'] = true;
          req.headers['Authorization'] = 'Bearer ${await _tokens.access}';
          try {
            return handler.resolve(await dio.fetch(req));
          } on DioException catch (err) {
            return handler.next(err);
          }
        }
        handler.next(e);
      },
    ));
  }

  final TokenStorage _tokens;
  late final Dio dio;

  Future<bool> _refresh() async {
    final r = await _tokens.refresh;
    if (r == null) return false;
    try {
      final res = await Dio(BaseOptions(baseUrl: AppConfig.apiBase))
          .post('/api/auth/refresh/', data: {'refresh': r});
      await _tokens.save(
        access: res.data['access'] as String,
        refresh: res.data['refresh'] as String?,
      );
      return true;
    } catch (_) {
      await _tokens.clear();
      return false;
    }
  }
}
