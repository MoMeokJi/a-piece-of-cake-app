import 'package:cake/data/data_source/store/app_store_lookup_api.dart';
import 'package:cake/data/data_source/store/play_update_api.dart';
import 'package:cake/domain/model/store_update_status.dart';
import 'package:cake/domain/repository/store_update_repository.dart';
import 'package:cake/utils/app_logger.dart';
import 'package:cake/utils/version_compare.dart';

/// iOS는 iTunes lookup의 버전을 내 버전과 비교하고, Android는 Play가 주는
/// 가용 여부를 그대로 쓴다. 어느 쪽이든 실패·타임아웃은 [StoreUpdateUnknown].
class StoreUpdateRepositoryImpl implements StoreUpdateRepository {
  final AppStoreLookupApi _appStore;
  final PlayUpdateApi _play;
  final bool _isIOS;
  final Duration _timeout;

  StoreUpdateRepositoryImpl({
    required AppStoreLookupApi appStore,
    required PlayUpdateApi play,
    required bool isIOS,
    Duration timeout = const Duration(seconds: 5),
  }) : _appStore = appStore,
       _play = play,
       _isIOS = isIOS,
       _timeout = timeout;

  @override
  Future<StoreUpdateStatus> check(String currentVersion) async {
    try {
      return _isIOS
          ? await _checkAppStore(currentVersion).timeout(_timeout)
          : await _checkPlay().timeout(_timeout);
    } catch (e) {
      // 스토어 조회 실패로 앱을 막지 않는다.
      AppLogger.error('스토어 버전 조회 실패(무시): $e');
      return const StoreUpdateUnknown();
    }
  }

  Future<StoreUpdateStatus> _checkAppStore(String currentVersion) async {
    final latest = await _appStore.fetchLatestVersion();
    if (latest == null) return const StoreUpdateUnknown();
    return compareVersions(currentVersion, latest) < 0
        ? StoreUpdateAvailable(latest)
        : const StoreUpToDate();
  }

  Future<StoreUpdateStatus> _checkPlay() async {
    final info = await _play.fetch();
    if (!info.updateAvailable) return const StoreUpToDate();
    return StoreUpdateAvailable(
      info.availableVersionCode?.toString() ?? 'available',
    );
  }
}
