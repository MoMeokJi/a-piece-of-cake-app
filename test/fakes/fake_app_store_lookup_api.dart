import 'dart:async';

import 'package:cake/data/data_source/store/app_store_lookup_api.dart';

class FakeAppStoreLookupApi implements AppStoreLookupApi {
  String? version;
  Object? error;

  /// 있으면 이 Future를 돌려준다 (타임아웃 테스트용).
  Completer<String?>? pending;

  @override
  Future<String?> fetchLatestVersion() {
    if (pending != null) return pending!.future;
    if (error != null) return Future.error(error!);
    return Future.value(version);
  }
}
