import 'package:cake/domain/model/store_update_status.dart';
import 'package:cake/domain/repository/store_update_repository.dart';

class FakeStoreUpdateRepository implements StoreUpdateRepository {
  StoreUpdateStatus status = const StoreUpdateUnknown();
  final List<String> checkedVersions = [];

  @override
  Future<StoreUpdateStatus> check(String currentVersion) async {
    checkedVersions.add(currentVersion);
    return status;
  }
}
