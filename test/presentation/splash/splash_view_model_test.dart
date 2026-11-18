import 'package:cake/domain/enum/app_init_state.dart';
import 'package:cake/domain/model/app_version_info.dart';
import 'package:cake/domain/model/store_update_status.dart';
import 'package:cake/presentation/splash/splash_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_app_prefs_repository.dart';
import '../../fakes/fake_app_version_repository.dart';
import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_legacy_data_cleanup_service.dart';
import '../../fakes/fake_store_update_repository.dart';

Future<void> settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  late FakeAppVersionRepository versionRepo;
  late FakeAuthRepository authRepo;
  late FakeAppPrefsRepository prefsRepo;
  late FakeLegacyDataCleanupService cleanup;
  late FakeStoreUpdateRepository storeRepo;

  setUp(() {
    versionRepo = FakeAppVersionRepository();
    authRepo = FakeAuthRepository();
    prefsRepo = FakeAppPrefsRepository();
    cleanup = FakeLegacyDataCleanupService();
    storeRepo = FakeStoreUpdateRepository();
  });

  SplashViewModel build() => SplashViewModel(
    versionRepo: versionRepo,
    authRepo: authRepo,
    prefsRepo: prefsRepo,
    legacyCleanup: cleanup,
    storeRepo: storeRepo,
    minimumDuration: Duration.zero,
  );

  test('최소 버전보다 낮으면 강제 업데이트', () async {
    versionRepo.currentVersion = '1.1.0';
    versionRepo.info = const AppVersionInfo(
      minVersion: '2.0.0',
      storeUrl: 'https://store',
    );
    storeRepo.status = const StoreUpdateAvailable('2.0.0');

    final vm = build();
    await settle();

    expect(vm.state, AppInitState.forceUpdate);
    await vm.openStore();
    expect(versionRepo.openedStoreUrls, ['https://store']);
  });

  test('버전 정보가 없으면(null) 막지 않는다', () async {
    versionRepo.info = null;
    final vm = build();
    await settle();

    expect(vm.state, AppInitState.navigateToLogin);
  });

  test('업데이트 후 첫 실행: 옛 세션이 있었으면 정리하고 계정 변경 안내를 띄운다', () async {
    prefsRepo.legacyCleanupDone = false;
    authRepo.hasSessionValue = true;

    final vm = build();
    await settle();

    expect(cleanup.cleanupCallCount, 1);
    expect(prefsRepo.legacyCleanupDone, isTrue);
    expect(vm.state, AppInitState.showAccountMigrationNotice);

    await vm.acknowledgeMigrationNotice();
    expect(prefsRepo.migrationNoticeShown, isTrue);
    expect(vm.state, AppInitState.navigateToLogin);
  });

  test('업데이트 후 첫 실행이지만 옛 세션이 없었으면 안내 없이 로그인으로', () async {
    prefsRepo.legacyCleanupDone = false;
    authRepo.hasSessionValue = false;

    final vm = build();
    await settle();

    expect(cleanup.cleanupCallCount, 1);
    expect(vm.state, AppInitState.navigateToLogin);
  });

  test('세션이 있으면 FCM 토큰을 등록하고 홈으로', () async {
    authRepo.hasSessionValue = true;

    final vm = build();
    await settle();

    expect(vm.state, AppInitState.navigateToHome);
    expect(authRepo.registerFcmCallCount, 1);
    expect(cleanup.cleanupCallCount, 0);
  });

  test('최소 버전 미만이고 스토어 조회가 실패하면 그래도 강제', () async {
    versionRepo.currentVersion = '1.1.0';
    versionRepo.info = const AppVersionInfo(minVersion: '2.0.0');
    storeRepo.status = const StoreUpdateUnknown();

    final vm = build();
    await settle();

    expect(vm.state, AppInitState.forceUpdate);
  });

  test('최소 버전 미만이어도 스토어에 받을 게 없으면 강제하지 않는다', () async {
    versionRepo.currentVersion = '1.1.0';
    versionRepo.info = const AppVersionInfo(minVersion: '2.0.0');
    storeRepo.status = const StoreUpToDate();

    final vm = build();
    await settle();

    expect(vm.state, AppInitState.navigateToLogin);
  });

  test('강제가 아니고 스토어에 새 버전이 있으면 선택 안내', () async {
    versionRepo.currentVersion = '2.0.0';
    versionRepo.info = null;
    storeRepo.status = const StoreUpdateAvailable('2.1.0');

    final vm = build();
    await settle();

    expect(vm.state, AppInitState.optionalUpdate);
    expect(storeRepo.checkedVersions, ['2.0.0']);
  });

  test('선택 안내를 닫으면 키를 저장하고 세션 분기로 간다', () async {
    versionRepo.currentVersion = '2.0.0';
    storeRepo.status = const StoreUpdateAvailable('2.1.0');
    authRepo.hasSessionValue = true;

    final vm = build();
    await settle();
    await vm.dismissOptionalUpdate();

    expect(prefsRepo.lastPromptedStoreVersion, '2.1.0');
    expect(vm.state, AppInitState.navigateToHome);
    expect(authRepo.registerFcmCallCount, 1);
  });

  test('같은 스토어 버전은 다시 안내하지 않는다', () async {
    versionRepo.currentVersion = '2.0.0';
    storeRepo.status = const StoreUpdateAvailable('2.1.0');
    prefsRepo.lastPromptedStoreVersion = '2.1.0';

    final vm = build();
    await settle();

    expect(vm.state, AppInitState.navigateToLogin);
  });

  test('스토어가 최신이면 그대로 진행', () async {
    versionRepo.currentVersion = '2.0.0';
    storeRepo.status = const StoreUpToDate();

    final vm = build();
    await settle();

    expect(vm.state, AppInitState.navigateToLogin);
  });

  test('선택 안내를 닫은 뒤에는 최소 대기 시간을 다시 기다리지 않는다', () async {
    versionRepo.currentVersion = '2.0.0';
    storeRepo.status = const StoreUpdateAvailable('2.1.0');

    final vm = SplashViewModel(
      versionRepo: versionRepo,
      storeRepo: storeRepo,
      authRepo: authRepo,
      prefsRepo: prefsRepo,
      legacyCleanup: cleanup,
      minimumDuration: const Duration(milliseconds: 300),
    );
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(vm.state, AppInitState.optionalUpdate);

    final stopwatch = Stopwatch()..start();
    await vm.dismissOptionalUpdate();
    stopwatch.stop();

    expect(vm.state, AppInitState.navigateToLogin);
    expect(stopwatch.elapsedMilliseconds, lessThan(150));
  });
}
