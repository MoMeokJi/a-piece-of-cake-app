import 'package:cake/domain/model/store_update_status.dart';

abstract interface class StoreUpdateRepository {
  /// [currentVersion]은 x.y.z. 조회 실패·타임아웃·개발 빌드면 [StoreUpdateUnknown].
  Future<StoreUpdateStatus> check(String currentVersion);
}
