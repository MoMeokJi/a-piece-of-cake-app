import 'dart:convert';

import 'package:cake/utils/app_logger.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// 서버 요청·응답을 종류별 아이콘과 함께 남긴다. 본문은 다음 줄에 들여 쓴다.
///
/// ```
/// [API] 📤 REQ GET /diaries/question
/// [API] ✅ 200 GET /diaries/question · 53ms
///          └ {"questions":[...]}
/// [API] ⚠️ 404 GET /diaries/9 · 40ms
///          └ {"code":"DIARY_NOT_FOUND"}
/// [API] ❌ 500 GET /diaries/question · 61042ms
/// [API] 🔌 connectionTimeout POST /diaries/free · 15003ms — 연결 시간 초과
/// ```
///
/// - 📤 요청 · ✅ 2xx · ↪️ 3xx · ⚠️ 4xx · ❌ 5xx · 🔌 응답 없음(오프라인·타임아웃)
/// - 헤더는 남기지 않는다 (Authorization 토큰).
/// - 본문 안의 토큰류 값은 `***`로 가린다 ([_secretKeys]).
/// - 본문은 [maxBodyLength]자까지만 남긴다. 사진 업로드(FormData)는 파일 이름·크기만.
/// - 본문은 릴리즈 빌드에서 남기지 않는다 (일기 내용이 기기 로그에 남지 않게). 요청 줄과 상태는 남긴다.
///
/// 401 재발급·재시도도 보이도록 AuthInterceptor보다 앞에 붙인다.
class ApiLogInterceptor extends Interceptor {
  static const int maxBodyLength = 1500;
  static const String _startKey = 'apiLogStartedAt';
  static const String _bodyIndent = '\n         └ ';

  static const Set<String> _secretKeys = {
    'accesstoken',
    'refreshtoken',
    'idtoken',
    'identitytoken',
    'authorizationcode',
    'fcmtoken',
    'token',
    'password',
  };

  final void Function(String message) _log;
  final bool _logBodies;

  ApiLogInterceptor({
    void Function(String message)? log,
    bool logBodies = !kReleaseMode,
  }) : _log = log ?? ((m) => AppLogger.log(m, tag: 'API')),
       _logBodies = logBodies;

  /// 상태 코드별 아이콘. null이면 응답을 못 받은 경우.
  @visibleForTesting
  static String iconFor(int? status) {
    if (status == null) return '🔌';
    if (status >= 500) return '❌';
    if (status >= 400) return '⚠️';
    if (status >= 300) return '↪️';
    return '✅';
  }

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[_startKey] = DateTime.now();
    final body = _logBodies ? _format(options.data) : null;
    _log(_join('📤 REQ ${_target(options)}', body));
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final options = response.requestOptions;
    final status = response.statusCode;
    final body = _logBodies ? _format(response.data) : null;
    _log(
      _join(
        '${iconFor(status)} $status ${_target(options)}${_elapsed(options)}',
        body,
      ),
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final options = err.requestOptions;
    final response = err.response;
    final status = response?.statusCode;
    final label = status?.toString() ?? err.type.name;
    final body = _logBodies && response != null ? _format(response.data) : null;
    final reason = response == null && err.message != null
        ? ' — ${err.message}'
        : '';
    _log(
      _join(
        '${iconFor(status)} $label ${_target(options)}${_elapsed(options)}$reason',
        body,
      ),
    );
    handler.next(err);
  }

  static String _target(RequestOptions o) {
    final query = o.queryParameters.isEmpty
        ? ''
        : '?${o.queryParameters.entries.map((e) => '${e.key}=${e.value}').join('&')}';
    return '${o.method} ${o.path}$query';
  }

  static String _elapsed(RequestOptions o) {
    final start = o.extra[_startKey];
    if (start is! DateTime) return '';
    return ' · ${DateTime.now().difference(start).inMilliseconds}ms';
  }

  static String _join(String head, String? body) =>
      body == null || body.isEmpty ? head : '$head$_bodyIndent$body';

  /// 로그에 남길 본문 문자열. 테스트에서도 쓴다.
  @visibleForTesting
  static String? format(Object? data) => _format(data);

  static String? _format(Object? data) {
    if (data == null) return null;
    final String text;
    if (data is FormData) {
      final fields = {
        for (final f in data.fields) f.key: _maskValue(f.key, f.value),
      };
      final files = [
        for (final f in data.files)
          '${f.key}=${f.value.filename ?? '?'}(${f.value.length}B)',
      ];
      text = 'form ${jsonEncode(fields)} files=$files';
    } else if (data is Map || data is List) {
      text = jsonEncode(_mask(data));
    } else if (data is String) {
      text = _maskJsonString(data);
    } else {
      text = data.toString();
    }
    if (text.length <= maxBodyLength) return text;
    return '${text.substring(0, maxBodyLength)}… (${text.length}자)';
  }

  static Object? _mask(Object? value) {
    if (value is Map) {
      return {
        for (final e in value.entries)
          e.key.toString(): _secretKeys.contains(e.key.toString().toLowerCase())
              ? '***'
              : _mask(e.value),
      };
    }
    if (value is List) return [for (final v in value) _mask(v)];
    return value;
  }

  static Object? _maskValue(String key, Object? value) =>
      _secretKeys.contains(key.toLowerCase()) ? '***' : value;

  static String _maskJsonString(String s) {
    try {
      final decoded = jsonDecode(s);
      if (decoded is Map || decoded is List) return jsonEncode(_mask(decoded));
    } on FormatException {
      // JSON이 아니면 그대로
    }
    return s;
  }
}
