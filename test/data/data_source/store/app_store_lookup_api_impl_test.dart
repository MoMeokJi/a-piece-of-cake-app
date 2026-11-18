import 'dart:convert';
import 'dart:typed_data';

import 'package:cake/data/data_source/store/app_store_lookup_api_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  late ResponseBody Function(RequestOptions options) responder;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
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
  late _FakeAdapter adapter;
  late AppStoreLookupApiImpl api;

  setUp(() {
    adapter = _FakeAdapter();
    final dio = Dio(BaseOptions(baseUrl: 'https://itunes.apple.com'))
      ..httpClientAdapter = adapter;
    api = AppStoreLookupApiImpl(dio: dio);
  });

  test('lookup 결과의 version을 돌려주고 경로·쿼리가 맞다', () async {
    adapter.responder = (_) => _json(200, {
      'resultCount': 1,
      'results': [
        {'version': '2.1.0'},
      ],
    });

    expect(await api.fetchLatestVersion(), '2.1.0');
    expect(adapter.requests.single.path, '/kr/lookup');
    expect(adapter.requests.single.queryParameters, {
      'bundleId': 'com.momeokji.cake',
    });
  });

  test('iTunes는 text/javascript로 주므로 문자열 본문도 JSON으로 푼다', () async {
    adapter.responder = (_) => ResponseBody.fromString(
      jsonEncode({
        'resultCount': 1,
        'results': [
          {'version': '1.0.0'},
        ],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['text/javascript; charset=utf-8'],
      },
    );

    expect(await api.fetchLatestVersion(), '1.0.0');
  });

  test('결과가 없으면 null', () async {
    adapter.responder = (_) => _json(200, {'resultCount': 0, 'results': []});

    expect(await api.fetchLatestVersion(), isNull);
  });
}
