import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;

  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
  });

  @override
  String toString() => message;
}

class ApiClient {
  String baseUrl;
  String? _token;
  int serverClockOffsetMs = 0;
  final http.Client _http;

  ApiClient({required this.baseUrl, http.Client? client})
      : _http = client ?? http.Client();

  String? get token => _token;

  void setToken(String? token) {
    _token = token;
  }

  void setBaseUrl(String url) {
    baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
  }

  Map<String, String> _headers() {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (_token != null && _token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $_token';
    }
    return map;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final parsed = Uri.parse('$baseUrl$path');
    if (query == null || query.isEmpty) return parsed;
    return parsed.replace(queryParameters: {...parsed.queryParameters, ...query});
  }

  Future<Map<String, dynamic>> get(String path, {Map<String, String>? query}) async {
    return _send(() => _http
        .get(_uri(path, query), headers: _headers())
        .timeout(const Duration(seconds: 15)));
  }

  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) async {
    return _send(() => _http
        .post(_uri(path), headers: _headers(), body: jsonEncode(body ?? {}))
        .timeout(const Duration(seconds: 15)));
  }

  Future<Map<String, dynamic>> put(String path, [Map<String, dynamic>? body]) async {
    return _send(() => _http
        .put(_uri(path), headers: _headers(), body: jsonEncode(body ?? {}))
        .timeout(const Duration(seconds: 15)));
  }

  Future<Map<String, dynamic>> patch(String path, [Map<String, dynamic>? body]) async {
    return _send(() => _http
        .patch(_uri(path), headers: _headers(), body: jsonEncode(body ?? {}))
        .timeout(const Duration(seconds: 15)));
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() request) async {
    try {
      final resp = await request();
      return _handleResponse(resp);
    } on ApiException {
      rethrow;
    } catch (_) {
      // Auto-fallback between USB adb reverse (127.0.0.1) and Android Emulator (10.0.2.2)
      final fallbacks = <String>[
        if (baseUrl == 'http://127.0.0.1:4000') 'http://10.0.2.2:4000',
        if (baseUrl == 'http://10.0.2.2:4000') 'http://127.0.0.1:4000',
      ];
      for (final alt in fallbacks) {
        final previous = baseUrl;
        baseUrl = alt;
        try {
          final resp = await request();
          return _handleResponse(resp);
        } on ApiException {
          rethrow;
        } catch (_) {
          baseUrl = previous;
        }
      }
      throw const ApiException(
        statusCode: 0,
        code: 'NETWORK_UNREACHABLE',
        message: 'Unable to reach server. Please ensure the backend is running.',
      );
    }
  }

  Map<String, dynamic> _handleResponse(http.Response resp) {
    // Track server clock offset to protect offline sync timestamps
    final serverTimeHeader = resp.headers['x-server-time-ms'];
    if (serverTimeHeader != null) {
      final serverMs = int.tryParse(serverTimeHeader);
      if (serverMs != null) {
        serverClockOffsetMs = serverMs - DateTime.now().millisecondsSinceEpoch;
      }
    }

    Map<String, dynamic> decoded = {};
    if (resp.body.isNotEmpty) {
      try {
        final raw = jsonDecode(resp.body);
        if (raw is Map<String, dynamic>) {
          decoded = raw;
        }
      } catch (_) {
        // Non-JSON response
      }
    }

    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return decoded;
    }

    final err = decoded['error'];
    final code = err is Map ? (err['code']?.toString() ?? 'API_ERROR') : 'HTTP_${resp.statusCode}';
    final message = err is Map
        ? (err['message']?.toString() ?? 'Request failed (${resp.statusCode})')
        : 'Request failed (${resp.statusCode})';

    throw ApiException(statusCode: resp.statusCode, code: code, message: message);
  }
}
