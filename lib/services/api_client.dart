import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class KlenzApiClient {
  static const _tokenKey = 'klenz_jwt_token';
  static const _refreshTokenKey = 'klenz_refresh_token';
  static const _baseUrlKey = 'klenz_api_base_url';

  String _baseUrl = defaultBaseUrl();
  String? _token;
  String? _refreshToken;

  static String defaultBaseUrl() {
    if (kIsWeb) return 'http://localhost:8000/api/v1';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://localhost:8000/api/v1';
  }

  String get baseUrl => _baseUrl;
  String? get token => _token;
  bool get hasToken => _token != null && _token!.isNotEmpty;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
    _refreshToken = prefs.getString(_refreshTokenKey);
    final savedUrl = prefs.getString(_baseUrlKey);
    if (savedUrl != null && savedUrl.trim().isNotEmpty) {
      _baseUrl = savedUrl.trim();
    }
  }

  Future<void> setBaseUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    _baseUrl = cleaned.endsWith('/api/v1') ? cleaned : '$cleaned/api/v1';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, _baseUrl);
  }

  Future<void> setToken(String? token, {String? refreshToken}) async {
    _token = token;
    if (refreshToken != null) _refreshToken = refreshToken;
    final prefs = await SharedPreferences.getInstance();
    if (token == null || token.isEmpty) {
      await prefs.remove(_tokenKey);
      await prefs.remove(_refreshTokenKey);
      _refreshToken = null;
    } else {
      await prefs.setString(_tokenKey, token);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await prefs.setString(_refreshTokenKey, refreshToken);
      }
    }
  }

  String? get refreshToken => _refreshToken;

  Map<String, String> _headers({bool jsonBody = true}) {
    final h = <String, String>{};
    if (jsonBody) h['Content-Type'] = 'application/json';
    if (_token != null && _token!.isNotEmpty) {
      h['Authorization'] = 'Bearer $_token';
    }
    return h;
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Future<dynamic> get(String path) async {
    try {
      final resp = await http
          .get(_uri(path), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 35));
      return _decode(resp);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Cannot reach backend at $_baseUrl ($e)');
    }
  }

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) async {
    try {
      final resp = await http
          .post(
            _uri(path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: 30));
      return _decode(resp);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Cannot reach backend at $_baseUrl ($e)');
    }
  }

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) async {
    try {
      final resp = await http
          .put(
            _uri(path),
            headers: _headers(),
            body: body != null ? jsonEncode(body) : null,
          )
          .timeout(const Duration(seconds: 20));
      return _decode(resp);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Cannot reach backend at $_baseUrl ($e)');
    }
  }

  Future<void> delete(String path) async {
    try {
      final resp = await http
          .delete(_uri(path), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode >= 400) {
        _decode(resp);
      }
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Cannot reach backend at $_baseUrl ($e)');
    }
  }

  Future<dynamic> uploadMultipart({
    required String path,
    required String filename,
    required Uint8List bytes,
    required String category,
  }) async {
    try {
      final req = http.MultipartRequest('POST', _uri(path));
      if (_token != null && _token!.isNotEmpty) {
        req.headers['Authorization'] = 'Bearer $_token';
      }
      req.fields['category'] = category;
      req.files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
      final streamed = await req.send().timeout(const Duration(seconds: 40));
      final resp = await http.Response.fromStream(streamed);
      return _decode(resp);
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Upload failed: $e');
    }
  }

  Future<Uint8List> downloadBytes(String path) async {
    try {
      final resp = await http
          .get(_uri(path), headers: _headers(jsonBody: false))
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode >= 400) {
        _decode(resp);
      }
      return resp.bodyBytes;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Download failed: $e');
    }
  }

  dynamic _decode(http.Response resp) {
    if (resp.statusCode == 204 || resp.body.isEmpty) return null;
    dynamic decoded;
    try {
      decoded = jsonDecode(resp.body);
    } catch (_) {
      if (resp.statusCode >= 400) {
        throw ApiException(resp.body, statusCode: resp.statusCode);
      }
      return resp.body;
    }
    if (resp.statusCode >= 400) {
      final detail = decoded is Map && decoded['detail'] != null
          ? decoded['detail'].toString()
          : 'Request failed (${resp.statusCode})';
      throw ApiException(detail, statusCode: resp.statusCode);
    }
    return decoded;
  }
}
