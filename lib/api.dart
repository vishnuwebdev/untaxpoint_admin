import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Error returned by the API: `{ error: { code, message, details } }`.
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, [this.details]);
  final int status;
  final String code;
  final String message;
  final dynamic details;

  /// A message suitable for showing to the admin, including field errors.
  String get friendly {
    if (details is List && (details as List).isNotEmpty) {
      final fields = (details as List)
          .whereType<Map>()
          .map((d) => '${d['field']}: ${d['message']}')
          .join('\n');
      if (fields.isNotEmpty) return '$message\n$fields';
    }
    return message;
  }

  @override
  String toString() => friendly;
}

class ApiResult {
  ApiResult(this.data, this.meta);
  final dynamic data;
  final Map<String, dynamic>? meta;

  Map<String, dynamic> get map => Map<String, dynamic>.from(data as Map);
  List<Map<String, dynamic>> get list =>
      (data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  int get total => (meta?['total'] as num?)?.toInt() ?? 0;
  int get totalPages => (meta?['totalPages'] as num?)?.toInt() ?? 1;
}

/// A picked image ready for upload.
class UploadFile {
  UploadFile(this.name, this.bytes, this.mimeType);
  final String name;
  final Uint8List bytes;
  final String mimeType;
}

/// Talks to the UNTAXPOINT API (/api/v1/admin) and keeps the admin session.
class Api {
  Api._();
  static final Api instance = Api._();

  /// Defaults to the live API server (VPS).
  /// For a local API: flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000
  static const String baseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'http://63.142.251.228:3000');
  static const String _prefix = '/api/v1/admin';
  static const String _refreshKey = 'untaxpoint_admin_refresh';

  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshing;

  /// The signed-in admin (null when signed out).
  final ValueNotifier<Map<String, dynamic>?> admin = ValueNotifier(null);

  bool can(String permission) {
    final perms = (admin.value?['permissions'] as List?)?.cast<String>() ?? const [];
    return perms.contains('*') || perms.contains(permission);
  }

  // ------------------------------------------------------------------ session
  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    _refreshToken = prefs.getString(_refreshKey);
    if (_refreshToken != null) await _refresh();
  }

  Future<void> login(String email, String password) async {
    final res = await _raw('POST', '/auth/login', body: {'email': email, 'password': password}, auth: false);
    await _applySession(res.map);
  }

  Future<void> logout() async {
    final token = _refreshToken;
    await _clearSession();
    if (token != null) {
      try {
        await _raw('POST', '/auth/logout', body: {'refreshToken': token}, auth: false);
      } catch (_) {}
    }
  }

  Future<void> _applySession(Map<String, dynamic> data) async {
    final tokens = Map<String, dynamic>.from(data['tokens'] as Map);
    _accessToken = tokens['accessToken'] as String;
    _refreshToken = tokens['refreshToken'] as String;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_refreshKey, _refreshToken!);
    admin.value = Map<String, dynamic>.from(data['admin'] as Map);
  }

  Future<void> _clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_refreshKey);
    admin.value = null;
  }

  /// Refresh the access token once, even if several requests ask at the same time.
  Future<bool> _refresh() {
    final existing = _refreshing;
    if (existing != null) return existing;
    final future = _doRefresh();
    _refreshing = future;
    future.whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
    return future;
  }

  Future<bool> _doRefresh() async {
    try {
      if (_refreshToken == null) return false;
      final res = await _raw('POST', '/auth/refresh', body: {'refreshToken': _refreshToken}, auth: false);
      await _applySession(res.map);
      return true;
    } catch (_) {
      await _clearSession();
      return false;
    }
  }

  // ------------------------------------------------------------------ requests
  Future<ApiResult> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);
  Future<ApiResult> post(String path, [Object? body]) => _send('POST', path, body: body ?? const {});
  Future<ApiResult> patch(String path, Object body) => _send('PATCH', path, body: body);
  Future<ApiResult> put(String path, Object body) => _send('PUT', path, body: body);
  Future<ApiResult> delete(String path) => _send('DELETE', path);

  /// POST with an Idempotency-Key so a double click never creates two transactions.
  Future<ApiResult> postOnce(String path, Object body, String idempotencyKey) =>
      _send('POST', path, body: body, headers: {'Idempotency-Key': idempotencyKey});

  Future<ApiResult> _send(String method, String path,
      {Object? body, Map<String, dynamic>? query, Map<String, String>? headers}) async {
    try {
      return await _raw(method, path, body: body, query: query, headers: headers);
    } on ApiException catch (e) {
      if (e.status == 401 && e.code == 'token_invalid' && await _refresh()) {
        return _raw(method, path, body: body, query: query, headers: headers);
      }
      if (e.status == 401) await _clearSession();
      rethrow;
    }
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && '$v'.isNotEmpty) q[k] = '$v';
    });
    return Uri.parse('$baseUrl$_prefix$path').replace(queryParameters: q.isEmpty ? null : q);
  }

  Future<ApiResult> _raw(String method, String path,
      {Object? body, Map<String, dynamic>? query, Map<String, String>? headers, bool auth = true}) async {
    final h = <String, String>{
      'Content-Type': 'application/json',
      if (auth && _accessToken != null) 'Authorization': 'Bearer $_accessToken',
      ...?headers,
    };
    final req = http.Request(method, _uri(path, query))..headers.addAll(h);
    if (body != null && method != 'GET') req.body = jsonEncode(body);
    http.Response res;
    try {
      res = await http.Response.fromStream(await req.send());
    } catch (_) {
      throw ApiException(0, 'network_error', 'Cannot reach the API at $baseUrl. Is it running?');
    }
    return _decode(res);
  }

  ApiResult _decode(http.Response res) {
    dynamic json;
    try {
      json = res.body.isEmpty ? null : jsonDecode(res.body);
    } catch (_) {
      json = null;
    }
    if (res.statusCode >= 400) {
      final err = json is Map ? json['error'] : null;
      if (err is Map) {
        throw ApiException(res.statusCode, '${err['code']}', '${err['message']}', err['details']);
      }
      throw ApiException(res.statusCode, 'http_${res.statusCode}', 'Request failed (${res.statusCode})');
    }
    final meta = json is Map && json['meta'] is Map ? Map<String, dynamic>.from(json['meta'] as Map) : null;
    return ApiResult(json is Map ? json['data'] : json, meta);
  }

  /// GET a file (e.g. a PDF export) as bytes, refreshing the session once if needed.
  Future<Uint8List> getBytes(String path, {Map<String, dynamic>? query}) async {
    Future<Uint8List> attempt() async {
      final req = http.Request('GET', _uri(path, query));
      if (_accessToken != null) req.headers['Authorization'] = 'Bearer $_accessToken';
      http.Response res;
      try {
        res = await http.Response.fromStream(await req.send());
      } catch (_) {
        throw ApiException(0, 'network_error', 'Cannot reach the API at $baseUrl. Is it running?');
      }
      if (res.statusCode >= 400) _decode(res); // throws ApiException with the server's message
      return res.bodyBytes;
    }

    try {
      return await attempt();
    } on ApiException catch (e) {
      if (e.status == 401 && e.code == 'token_invalid' && await _refresh()) return attempt();
      if (e.status == 401) await _clearSession();
      rethrow;
    }
  }

  /// Upload event images (multipart, field "images").
  Future<ApiResult> uploadImages(String eventId, List<UploadFile> files) async {
    Future<ApiResult> attempt() async {
      final req = http.MultipartRequest('POST', _uri('/events/$eventId/images'));
      if (_accessToken != null) req.headers['Authorization'] = 'Bearer $_accessToken';
      for (final f in files) {
        req.files.add(http.MultipartFile.fromBytes('images', f.bytes,
            filename: f.name, contentType: MediaType.parse(f.mimeType)));
      }
      http.Response res;
      try {
        res = await http.Response.fromStream(await req.send());
      } catch (_) {
        throw ApiException(0, 'network_error', 'Cannot reach the API at $baseUrl. Is it running?');
      }
      return _decode(res);
    }

    try {
      return await attempt();
    } on ApiException catch (e) {
      if (e.status == 401 && await _refresh()) return attempt();
      rethrow;
    }
  }
}

final api = Api.instance;

final _rng = Random();

/// A random key for Idempotency-Key headers.
String newIdempotencyKey() =>
    '${DateTime.now().microsecondsSinceEpoch}-${_rng.nextInt(1000000000)}';
