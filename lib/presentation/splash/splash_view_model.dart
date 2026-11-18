import 'package:cake/domain/enum/app_init_state.dart';
import 'package:cake/domain/model/app_version_info.dart';
import 'package:cake/domain/model/store_update_status.dart';
import 'package:cake/domain/repository/app_prefs_repository.dart';
import 'package:cake/domain/repository/app_version_repository.dart';
import 'package:cake/domain/repository/auth_repository.dart';
import 'package:cake/domain/repository/store_update_repository.dart';
import 'package:cake/domain/service/legacy_data_cleanup_service.dart';
import 'package:cake/utils/app_logger.dart';
import 'package:cake/utils/version_compare.dart';
import 'package:flutter/foundation.dart';

class SplashViewModel extends ChangeNotifier {
  final AppVersionRepository _versionRepo;
  final StoreUpdateRepository _storeRepo;
  final AuthRepository _authRepo;
  final AppPrefsRepository _prefsRepo;
  final LegacyDataCleanupService _legacyCleanup;

  /// 테스트에서 0으로 줄인다.
  final Duration minimumDuration;

  SplashViewModel({
    required AppVersionRepository versionRepo,
    required StoreUpdateRepository storeRepo,
    required AuthRepository authRepo,
    required AppPrefsRepository prefsRepo,
    required LegacyDataCleanupService legacyCleanup,
    this.minimumDuration = const Duration(milliseconds: 1200),
  }) : _versionRepo = versionRepo,
       _storeRepo = storeRepo,
       _authRepo = authRepo,
       _prefsRepo = prefsRepo,
       _legacyCleanup = legacyCleanup {
    _init();
  }

  AppInitState _state = AppInitState.initializing;
  AppInitState get state => _state;

  AppVersionInfo? _versionInfo;
  AppVersionInfo? get versionInfo => _versionInfo;

  /// 선택 안내를 띄운 스토어 버전키. 닫을 때 prefs에 저장한다.
  String? _pendingStoreVersionKey;

  /// 스플래시가 시작된 시각. 선택 안내를 닫고 이어 갈 때 최소 대기를 다시 세지 않도록 남긴다.
  late final DateTime _startTime = DateTime.now();

  Future<void> _init() async {
    final startTime = _startTime;
    try {
      // 1. 버전 판단: 서버 최소 버전(③)과 스토어 최신 버전(②)을 동시에 묻는다.
      //    둘 다 실패를 null/unknown으로 삼키므로 Future.wait가 깨지지 않는다.
      final current = await _versionRepo.getCurrentVersion();
      final (info, store) = await (
        _versionRepo.getVersionInfo(),
        _storeRepo.check(current),
      ).wait;

      // 강제: 최소 버전 미만이고, 스토어가 "업데이트 없음"이라고 답하지 않았을 때.
      // 스토어에 받을 게 없으면 사용자가 갇히므로 강제하지 않는다.
      if (info != null &&
          compareVersions(current, info.minVersion) < 0 &&
          store is! StoreUpToDate) {
        _versionInfo = info;
        await _ensureMinimumDelay(startTime);
        _set(AppInitState.forceUpdate);
        return;
      }

      // 선택: 스토어에 새 버전이 있고, 그 버전으로 아직 안내한 적이 없을 때.
      if (store is StoreUpdateAvailable &&
          await _prefsRepo.getLastPromptedStoreVersion() != store.versionKey) {
        _versionInfo = info;
        _pendingStoreVersionKey = store.versionKey;
        await _ensureMinimumDelay(startTime);
        _set(AppInitState.optionalUpdate);
        return;
      }

      await _continueAfterVersionCheck(startTime);
    } catch (e, stackTrace) {
      AppLogger.error('SplashViewModel init error: $e\n$stackTrace');
      _set(AppInitState.navigateToLogin);
    }
  }

  /// 선택 업데이트 안내를 닫았을 때(업데이트를 눌렀든 나중에를 눌렀든).
  /// 같은 스토어 버전으로 다시 묻지 않도록 키를 남기고 나머지 초기화를 이어 간다.
  Future<void> dismissOptionalUpdate() async {
    final key = _pendingStoreVersionKey;
    if (key != null) await _prefsRepo.setLastPromptedStoreVersion(key);
    _pendingStoreVersionKey = null;
    try {
      await _continueAfterVersionCheck(_startTime);
    } catch (e, stackTrace) {
      AppLogger.error('SplashViewModel resume error: $e\n$stackTrace');
      _set(AppInitState.navigateToLogin);
    }
  }

  Future<void> _continueAfterVersionCheck(DateTime startTime) async {
    // 2. deviceId 시절 데이터 정리 (업데이트 후 첫 실행 한 번)
    if (!await _prefsRepo.isLegacyCleanupDone()) {
      final hadLegacySession = await _authRepo.hasSession();
      await _legacyCleanup.cleanup();
      await _prefsRepo.markLegacyCleanupDone();
      if (hadLegacySession &&
          !await _prefsRepo.hasShownAccountMigrationNotice()) {
        await _ensureMinimumDelay(startTime);
        _set(AppInitState.showAccountMigrationNotice);
        return;
      }
    }

    // 3. 세션 유무로 분기
    await _ensureMinimumDelay(startTime);
    await _navigateBySession();
  }

  Future<void> _navigateBySession() async {
    final hasSession = await _authRepo.hasSession();
    AppLogger.log('Session check - hasSession: $hasSession');
    if (hasSession) {
      // 실패해도 진행을 막지 않는다.
      await _authRepo.registerFcmToken();
    }
    _set(
      hasSession ? AppInitState.navigateToHome : AppInitState.navigateToLogin,
    );
  }

  /// 계정 방식 변경 안내를 닫았을 때
  Future<void> acknowledgeMigrationNotice() async {
    await _prefsRepo.markAccountMigrationNoticeShown();
    _set(AppInitState.navigateToLogin);
  }

  Future<void> openStore() => _versionRepo.openStore(_versionInfo?.storeUrl);

  Future<void> _ensureMinimumDelay(DateTime startTime) async {
    final elapsed = DateTime.now().difference(startTime);
    if (elapsed < minimumDuration) {
      await Future.delayed(minimumDuration - elapsed);
    }
  }

  void _set(AppInitState state) {
    _state = state;
    notifyListeners();
  }
}
