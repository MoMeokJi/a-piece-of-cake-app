import 'dart:convert';
import 'dart:typed_data';

import 'package:cake/data/data_source/api/api_log_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  late ResponseBody Function(RequestOptions options) responder;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (requestStream != null) {
      await for (final _ in requestStream) {}
    }
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int statusCode, Object body) => ResponseBody.fromString(
  jsonEncode(body),
  statusCode,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

void main() {
  late List<String> logs;
  late _FakeAdapter adapter;
  late Dio dio;

  setUp(() {
    logs = [];
    adapter = _FakeAdapter();
    dio = Dio(BaseOptions(baseUrl: 'https://test.example'))
      ..httpClientAdapter = adapter
      ..interceptors.add(ApiLogInterceptor(log: logs.add, logBodies: true));
  });

  test('요청과 응답을 메서드·경로·상태·본문으로 남긴다', () async {
    adapter.responder = (_) => _json(200, {
      'questions': ['기분이 어때?'],
    });

    await dio.get('/diaries/question', queryParameters: {'page': 1});

    expect(logs.first, '📤 REQ GET /diaries/question?page=1');
    expect(logs.last, startsWith('✅ 200 GET /diaries/question?page=1 · '));
    expect(logs.last, endsWith('\n         └ {"questions":["기분이 어때?"]}'));
  });

  test('서버 에러는 아이콘·상태·응답 본문으로 남긴다', () async {
    adapter.responder = (_) => _json(500, {'code': 'INTERNAL_ERROR'});

    await expectLater(
      dio.get('/diaries/question'),
      throwsA(isA<DioException>()),
    );

    expect(logs.last, startsWith('❌ 500 GET /diaries/question · '));
    expect(logs.last, endsWith('└ {"code":"INTERNAL_ERROR"}'));
  });

  test('4xx는 ⚠️, 응답이 없으면 🔌 와 원인으로 남긴다', () async {
    adapter.responder = (_) => _json(404, {'code': 'DIARY_NOT_FOUND'});
    await expectLater(dio.get('/diaries/9'), throwsA(isA<DioException>()));
    expect(logs.last, startsWith('⚠️ 404 GET /diaries/9 · '));

    adapter.responder = (o) => throw DioException.connectionTimeout(
      timeout: const Duration(seconds: 15),
      requestOptions: o,
    );
    await expectLater(dio.post('/diaries/free'), throwsA(isA<DioException>()));
    expect(logs.last, startsWith('🔌 connectionTimeout POST /diaries/free · '));
  });

  test('본문의 토큰류 값은 가린다 (요청·응답 모두)', () async {
    adapter.responder = (_) =>
        _json(200, {'accessToken': 'secret-a', 'refreshToken': 'secret-r'});

    await dio.post(
      '/auth/login',
      data: {'idToken': 'secret-id', 'provider': 'GOOGLE'},
    );

    final all = logs.join('\n');
    expect(all, isNot(contains('secret')));
    expect(all, contains('"provider":"GOOGLE"'));
    expect(all, contains('"accessToken":"***"'));
  });

  test('긴 본문은 자르고 전체 길이를 적는다', () {
    final text = ApiLogInterceptor.format('x' * 3000)!;
    expect(text.length, lessThan(ApiLogInterceptor.maxBodyLength + 20));
    expect(text, endsWith('(3000자)'));
  });

  test('logBodies가 false면 본문 없이 요청 줄만 남긴다', () async {
    final quiet = <String>[];
    dio.interceptors
      ..clear()
      ..add(ApiLogInterceptor(log: quiet.add, logBodies: false));
    adapter.responder = (_) => _json(200, {'summary': '일기 내용'});

    await dio.get('/diaries/1');

    expect(quiet.join('\n'), isNot(contains('일기 내용')));
    expect(quiet.last, startsWith('✅ 200 GET /diaries/1 · '));
    expect(quiet.last, isNot(contains('└')));
  });
}
