import 'dart:convert';

import 'package:cake/config/app_config.dart';
import 'package:cake/data/data_source/store/app_store_lookup_api.dart';
import 'package:dio/dio.dart';

/// `https://itunes.apple.com/kr/lookup?bundleId=…`. 앱 서버와 무관하므로
/// 인터셉터 없는 별도 [Dio]를 받는다.
class AppStoreLookupApiImpl implements AppStoreLookupApi {
  final Dio _dio;
  final String _bundleId;

  AppStoreLookupApiImpl({
    required Dio dio,
    String bundleId = AppConfig.bundleId,
  }) : _dio = dio,
       _bundleId = bundleId;

  @override
  Future<String?> fetchLatestVersion() async {
    final response = await _dio.get<dynamic>(
      '/kr/lookup',
      queryParameters: {'bundleId': _bundleId},
    );
    // iTunes는 content-type을 text/javascript로 주므로 dio가 JSON으로 풀지 않는다.
    final data = response.data;
    final body = data is String ? jsonDecode(data) : data;
    if (body is! Map) return null;
    final results = body['results'];
    if (results is! List || results.isEmpty) return null;
    final first = results.first;
    if (first is! Map) return null;
    return first['version'] as String?;
  }
}
