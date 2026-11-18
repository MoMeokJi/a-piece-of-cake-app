import 'package:cake/data/data_source/store/play_update_api.dart';

class FakePlayUpdateApi implements PlayUpdateApi {
  PlayUpdateInfo? info;
  Object? error;

  @override
  Future<PlayUpdateInfo> fetch() {
    if (error != null) return Future.error(error!);
    return Future.value(info);
  }
}
