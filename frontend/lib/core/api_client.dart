import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'config.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.code = 'error'});

  final String message;
  final int status;
  final String code;

  bool get isNetwork => status == 0;

  @override
  String toString() => message;
}

/// Thin JSON client for the AdaptFit API. Token handling lives here so every
/// request is authenticated the same way.
class ApiClient {
  ApiClient({String? baseUrl, http.Client? client})
      : baseUrl = baseUrl ?? apiBaseUrl(),
        _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;
  String? token;

  /// Called when a signed-in request is rejected with 401 (expired or deleted account).
  void Function()? onUnauthorized;

  Uri _uri(String path, Map<String, String>? query) {
    final uri = Uri.parse('$baseUrl/api$path');
    if (query == null || query.isEmpty) return uri;
    return uri.replace(queryParameters: query);
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => _send('POST', path, body: body);
  Future<dynamic> put(String path, [Object? body]) => _send('PUT', path, body: body);
  Future<dynamic> delete(String path, {Object? body}) => _send('DELETE', path, body: body);

  Future<dynamic> _send(String method, String path,
      {Map<String, String>? query, Object? body}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final uri = _uri(path, query);
    final Future<http.Response> request;
    switch (method) {
      case 'GET':
        request = _client.get(uri, headers: headers);
        break;
      case 'POST':
        request = _client.post(uri, headers: headers, body: jsonEncode(body ?? {}));
        break;
      case 'PUT':
        request = _client.put(uri, headers: headers, body: jsonEncode(body ?? {}));
        break;
      case 'DELETE':
        request = _client.delete(uri,
            headers: headers, body: body == null ? null : jsonEncode(body));
        break;
      default:
        throw ArgumentError('Unsupported method $method');
    }

    http.Response res;
    try {
      res = await request.timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw ApiException(
          'The server took too long to respond. Check your connection and try again.');
    } catch (_) {
      throw ApiException('Cannot reach the server. Check your internet connection.');
    }

    dynamic decoded;
    final text = utf8.decode(res.bodyBytes);
    if (text.isNotEmpty) {
      try {
        decoded = jsonDecode(text);
      } catch (_) {
        decoded = null;
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return decoded;

    if (res.statusCode == 401 && token != null) {
      onUnauthorized?.call();
    }
    String message = 'Something went wrong (${res.statusCode}). Please try again.';
    String code = 'error';
    if (decoded is Map && decoded['error'] is Map) {
      final err = decoded['error'] as Map;
      message = (err['message'] ?? message).toString();
      code = (err['code'] ?? code).toString();
    }
    throw ApiException(message, status: res.statusCode, code: code);
  }
}
