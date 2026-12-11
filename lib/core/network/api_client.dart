import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

import '../auth/auth_refresh_service.dart';
import '../auth/auth_service.dart';
import '../auth/auth_session_manager.dart';
import '../config/app_config.dart';
import '../locale/sedi_locale_controller.dart';
import '../plans/plan_limit_box.dart';
import 'api_error.dart';
import 'api_response.dart';

/// Centralized HTTP client returning backend-standard ApiResponse<T>.
/// Maps HTTP and network errors to ApiResponse(ok: false, error: ApiError).
/// See: frontend/docs/FRONTEND_BACKEND_ALIGNMENT.md
class ApiClient {
  final String baseUrl;
  final Duration timeout;

  ApiClient({
    String? baseUrl,
    this.timeout = const Duration(seconds: 15),
  }) : baseUrl = baseUrl ?? AppConfig.baseUrl;

  Future<Map<String, String>> _headers({
    Map<String, String>? extraHeaders,
    String? accessToken,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };
    final token = accessToken ?? await AuthService.getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (extraHeaders != null && extraHeaders.isNotEmpty) {
      headers.addAll(extraHeaders);
    }
    return headers;
  }

  bool _shouldAttemptRefresh(String path, int statusCode) {
    if (statusCode != 401) return false;
    if (path.startsWith('/auth/refresh') || path.startsWith('/auth/logout')) {
      return false;
    }
    return true;
  }

  Future<http.Response> _withAuthRetry(
    String path,
    Future<http.Response> Function(Map<String, String> headers) send, {
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
  }) async {
    var headers = await _headers(
      extraHeaders: extraHeaders,
      accessToken: accessToken,
    );
    var response = await send(headers);
    if (!_shouldAttemptRefresh(path, response.statusCode)) {
      return response;
    }

    final outcome = await AuthRefreshService.refreshOnce();
    if (outcome == AuthRefreshOutcome.transientFailure) {
      // Timeout / network / in-flight ambiguity — do not force logout.
      return response;
    }
    if (outcome != AuthRefreshOutcome.success) {
      if (recoverSessionOn401) {
        await AuthSessionManager.forceLogoutAndNavigate();
      }
      return response;
    }

    headers = await _headers(extraHeaders: extraHeaders, accessToken: accessToken);
    response = await send(headers);
    if (response.statusCode == 401 && recoverSessionOn401) {
      await AuthSessionManager.forceLogoutAndNavigate();
    }
    return response;
  }

  /// PATCH [path] returning the raw HTTP response (for endpoint-specific parsers).
  Future<http.Response> patchHttpResponse(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
  }) async {
    var uri = Uri.parse('$baseUrl$path');
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: queryParams);
    }
    return _withAuthRetry(
      path,
      (headers) => http
          .patch(
        uri,
        headers: headers,
        body: body != null ? jsonEncode(body) : null,
      )
          .timeout(timeout, onTimeout: () {
        throw Exception('Request timeout');
      }),
      extraHeaders: extraHeaders,
      accessToken: accessToken,
      recoverSessionOn401: recoverSessionOn401,
    );
  }

  /// GET [path] returning the raw HTTP response (for endpoint-specific parsers).
  Future<http.Response> getHttpResponse(
    String path, {
    Map<String, String>? queryParams,
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
  }) async {
    final uri =
        Uri.parse('$baseUrl$path').replace(queryParameters: queryParams);
    return _withAuthRetry(
      path,
      (headers) => http
          .get(uri, headers: headers)
          .timeout(timeout, onTimeout: () {
        throw Exception('Request timeout');
      }),
      extraHeaders: extraHeaders,
      accessToken: accessToken,
      recoverSessionOn401: recoverSessionOn401,
    );
  }

  /// POST [path] with a JSON [body], returning the raw HTTP response (for binary / non-envelope endpoints such as POST /voice/speak).
  Future<http.Response> postHttpResponse(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
    String? accessToken,
    Duration? requestTimeout,
    bool recoverSessionOn401 = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final limit = requestTimeout ?? timeout;
    return _withAuthRetry(
      path,
      (headers) => http
          .post(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
          .timeout(limit, onTimeout: () {
        throw Exception('Request timeout');
      }),
      extraHeaders: extraHeaders,
      accessToken: accessToken,
      recoverSessionOn401: recoverSessionOn401,
    );
  }

  /// PUT [path] with a JSON [body], returning the raw HTTP response (for non-envelope endpoints such as PUT /voice/settings).
  Future<http.Response> putHttpResponse(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    return _withAuthRetry(
      path,
      (headers) => http
          .put(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
          .timeout(timeout, onTimeout: () {
        throw Exception('Request timeout');
      }),
      extraHeaders: extraHeaders,
      accessToken: accessToken,
      recoverSessionOn401: recoverSessionOn401,
    );
  }

  /// GET [path] with optional [queryParams]. Returns ApiResponse<T> using [parser] for body["data"].
  Future<ApiResponse<T>> get<T>(
    String path, {
    Map<String, String>? queryParams,
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
    required T? Function(Object? dataJson) parser,
  }) async {
    try {
      final uri =
          Uri.parse('$baseUrl$path').replace(queryParameters: queryParams);
      final response = await _withAuthRetry(
        path,
        (headers) => http
            .get(uri, headers: headers)
            .timeout(timeout, onTimeout: () {
          throw Exception('Request timeout');
        }),
        extraHeaders: extraHeaders,
        accessToken: accessToken,
        recoverSessionOn401: recoverSessionOn401,
      );

      return _handleResponse<T>(response, parser);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  /// POST [path] with optional [body] and [queryParams]. Returns ApiResponse<T> using [parser] for body["data"].
  Future<ApiResponse<T>> post<T>(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
    required T? Function(Object? dataJson) parser,
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(queryParameters: queryParams);
      }
      debugPrint('[API] POST $uri');
      final response = await _withAuthRetry(
        path,
        (headers) => http
            .post(
          uri,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        )
            .timeout(timeout, onTimeout: () {
          throw Exception('Request timeout');
        }),
        extraHeaders: extraHeaders,
        accessToken: accessToken,
        recoverSessionOn401: recoverSessionOn401,
      );
      debugPrint('[API] response status=${response.statusCode}');

      return _handleResponse<T>(response, parser);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  /// GET that returns raw JSON as data (no parser). Use when you need the whole envelope as Map.
  Future<ApiResponse<Map<String, dynamic>>> getRaw(String path,
      {Map<String, String>? queryParams}) async {
    return get<Map<String, dynamic>>(
      path,
      queryParams: queryParams,
      parser: (v) => v == null ? null : Map<String, dynamic>.from(v as Map),
    );
  }

  /// POST that returns raw JSON as data.
  Future<ApiResponse<Map<String, dynamic>>> postRaw(String path,
      {Map<String, dynamic>? body, Map<String, String>? extraHeaders}) async {
    return post<Map<String, dynamic>>(
      path,
      body: body,
      extraHeaders: extraHeaders,
      parser: (v) => v == null ? null : Map<String, dynamic>.from(v as Map),
    );
  }

  /// PUT [path] with optional [body]. Returns ApiResponse<T> using [parser] for body["data"].
  Future<ApiResponse<T>> put<T>(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
    Map<String, String>? extraHeaders,
    required T? Function(Object? dataJson) parser,
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(queryParameters: queryParams);
      }
      debugPrint('[API] PUT $uri');
      final response = await _withAuthRetry(
        path,
        (headers) => http
            .put(
          uri,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        )
            .timeout(timeout, onTimeout: () {
          throw Exception('Request timeout');
        }),
        extraHeaders: extraHeaders,
      );
      debugPrint('[API] response status=${response.statusCode}');
      return _handleResponse<T>(response, parser);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  /// PATCH [path] with optional [body]. Returns ApiResponse<T> using [parser] for body["data"].
  Future<ApiResponse<T>> patch<T>(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
    Map<String, String>? extraHeaders,
    String? accessToken,
    bool recoverSessionOn401 = true,
    required T? Function(Object? dataJson) parser,
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (queryParams != null && queryParams.isNotEmpty) {
        uri = uri.replace(queryParameters: queryParams);
      }
      debugPrint('[API] PATCH $uri');
      final response = await _withAuthRetry(
        path,
        (headers) => http
            .patch(
          uri,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        )
            .timeout(timeout, onTimeout: () {
          throw Exception('Request timeout');
        }),
        extraHeaders: extraHeaders,
        accessToken: accessToken,
        recoverSessionOn401: recoverSessionOn401,
      );
      debugPrint('[API] response status=${response.statusCode}');
      return _handleResponse<T>(response, parser);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  /// PUT that returns raw JSON. Treats whole response body as data (for backends that return object directly, no envelope).
  Future<ApiResponse<Map<String, dynamic>>> putRaw(String path,
      {Map<String, dynamic>? body, Map<String, String>? extraHeaders}) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      debugPrint('[API] PUT $uri');
      final response = await _withAuthRetry(
        path,
        (headers) => http
            .put(
          uri,
          headers: headers,
          body: body != null ? jsonEncode(body) : null,
        )
            .timeout(timeout, onTimeout: () {
          throw Exception('Request timeout');
        }),
        extraHeaders: extraHeaders,
      );
      debugPrint('[API] response status=${response.statusCode}');
      Map<String, dynamic> json;
      try {
        final decoded = jsonDecode(response.body);
        json = decoded is Map
            ? Map<String, dynamic>.from(decoded)
            : <String, dynamic>{};
      } catch (_) {
        return ApiResponse<Map<String, dynamic>>(
          ok: false,
          error: ApiError(code: 'PARSE_ERROR', message: 'Invalid JSON'),
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return ApiResponse<Map<String, dynamic>>(
          ok: true,
          data: json,
          statusCode: response.statusCode,
        );
      }
      final errorJson = json['error'];
      final ApiError error = errorJson != null && errorJson is Map
          ? ApiError.fromJson(Map<String, dynamic>.from(errorJson))
          : ApiError(
              code: 'HTTP_${response.statusCode}',
              message: json['detail']?.toString() ??
                  json['message']?.toString() ??
                  'Request failed',
            );
      return ApiResponse<Map<String, dynamic>>(
          ok: false, error: error, statusCode: response.statusCode);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  /// POST with no body and a custom [requestTimeout] (document reading / transcription can take longer than 15 s).
  /// A separate method on purpose: `post` keeps its signature so test stubs that override it stay valid.
  Future<ApiResponse<T>> postLongRunning<T>(
    String path, {
    Duration requestTimeout = const Duration(seconds: 90),
    required T? Function(Object? dataJson) parser,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      debugPrint('[API] POST (long) $uri');
      final response = await _withAuthRetry(
        path,
        (headers) => http.post(uri, headers: headers).timeout(requestTimeout,
            onTimeout: () {
          throw Exception('Request timeout');
        }),
      );
      debugPrint('[API] response status=${response.statusCode}');
      return _handleResponse<T>(response, parser);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  /// DELETE [path]. Returns ApiResponse<T> using [parser] for body["data"].
  Future<ApiResponse<T>> delete<T>(
    String path, {
    Map<String, String>? extraHeaders,
    required T? Function(Object? dataJson) parser,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      debugPrint('[API] DELETE $uri');
      final response = await _withAuthRetry(
        path,
        (headers) => http.delete(uri, headers: headers).timeout(timeout,
            onTimeout: () {
          throw Exception('Request timeout');
        }),
        extraHeaders: extraHeaders,
      );
      debugPrint('[API] response status=${response.statusCode}');
      return _handleResponse<T>(response, parser);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  /// POST multipart/form-data with ONE file part (documents, images, voice — R-021 / M4).
  Future<ApiResponse<T>> postMultipart<T>(
    String path, {
    required String fieldName,
    required List<int> bytes,
    required String filename,
    required String contentType,
    Duration uploadTimeout = const Duration(seconds: 60),
    required T? Function(Object? dataJson) parser,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      debugPrint('[API] POST (multipart) $uri');
      final response = await _withAuthRetry(path, (headers) async {
        final request = http.MultipartRequest('POST', uri);
        final h = Map<String, String>.from(headers)..remove('Content-Type');
        request.headers.addAll(h);
        request.files.add(http.MultipartFile.fromBytes(
          fieldName,
          bytes,
          filename: filename,
          contentType: MediaType.parse(contentType),
        ));
        final streamed = await request.send().timeout(uploadTimeout,
            onTimeout: () {
          throw Exception('Request timeout');
        });
        return http.Response.fromStream(streamed);
      });
      debugPrint('[API] response status=${response.statusCode}');
      return _handleResponse<T>(response, parser);
    } catch (e) {
      return _failureFromException(e);
    }
  }

  ApiResponse<T> _handleResponse<T>(
    http.Response response,
    T? Function(Object? dataJson) parser,
  ) {
    Map<String, dynamic> json;
    try {
      final decoded = jsonDecode(response.body);
      json = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : <String, dynamic>{};
    } catch (_) {
      return ApiResponse<T>(
        ok: false,
        error: ApiError(
          code: 'PARSE_ERROR',
          message: 'Invalid JSON: ${response.body.length} bytes',
        ),
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final hasEnvelope = json.containsKey('ok') ||
          json.containsKey('data') ||
          json.containsKey('error');
      if (hasEnvelope) {
        final r = ApiResponse.fromJson<T>(json, parser);
        return ApiResponse<T>(
            ok: r.ok,
            data: r.data,
            error: r.error,
            statusCode: response.statusCode);
      }
      final parsed = parser(json);
      return ApiResponse<T>(
        ok: parsed != null,
        data: parsed,
        error: parsed == null
            ? ApiError(
                code: 'PARSE_ERROR', message: 'Failed to parse success payload')
            : null,
        statusCode: response.statusCode,
      );
    }

    // R-138: the daily allowance of specialist tasks is used up -> one friendly box (fail-open), friendly error text.
    if (PlanLimitBox.isLimitBody(response.statusCode, json)) {
      PlanLimitBox.report(json);
      return ApiResponse<T>(
        ok: false,
        error: ApiError(
          code: '${json['detail']}',
          message: PlanLimitBox.messageFor(json, SediLocaleController.instance.languageCode),
        ),
        statusCode: response.statusCode,
      );
    }

    // HTTP error: map to ApiResponse with error from body or status
    final errorJson = json['error'];
    final ApiError error = errorJson != null && errorJson is Map
        ? ApiError.fromJson(Map<String, dynamic>.from(errorJson))
        : ApiError(
            code: 'HTTP_${response.statusCode}',
            message: json['detail']?.toString() ??
                json['message']?.toString() ??
                'Request failed with status ${response.statusCode}',
          );
    return ApiResponse<T>(
        ok: false, error: error, statusCode: response.statusCode);
  }

  ApiResponse<T> _failureFromException<T>(Object e) {
    final msg = e.toString();
    String code = 'NETWORK_ERROR';
    if (msg.toLowerCase().contains('timeout')) code = 'TIMEOUT';
    if (msg.toLowerCase().contains('connection refused') ||
        msg.toLowerCase().contains('socketexception') ||
        msg.toLowerCase().contains('failed host lookup')) {
      code = 'CONNECTION_ERROR';
    }
    return ApiResponse<T>(
      ok: false,
      error: ApiError(code: code, message: msg),
      statusCode: null,
    );
  }
}
