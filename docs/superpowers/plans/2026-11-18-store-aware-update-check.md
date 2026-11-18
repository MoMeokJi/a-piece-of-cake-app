# 스토어 기반 업데이트 체크 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 스플래시에서 서버 최소 버전과 스토어 최신 버전을 함께 보고 강제·선택 업데이트를 판단한다.

**Architecture:** domain에 `StoreUpdateRepository`(결과 `StoreUpdateStatus`)를 두고, data에서 iOS는 iTunes lookup(별도 Dio), Android는 `in_app_update`로 구현한다. `SplashViewModel`이 서버·스토어를 동시에 조회해 `forceUpdate` / `optionalUpdate` / 통과를 가르고, 선택 안내는 스토어 버전키를 prefs에 남겨 한 번만 띄운다.

**Tech Stack:** Flutter 3.47, dio 5, `in_app_update` 5.0.0, package_info_plus, shared_preferences

**Spec:** `docs/superpowers/specs/2026-11-18-store-aware-update-check-design.md`

## Global Constraints

- `lib/domain/`은 `package:cake/`·`freezed_annotation` 외 import 금지. presentation은 `lib/data/data_source/`를 직접 쓰지 않는다 (`test/architecture_test.dart`).
- 버전 비교는 `lib/utils/version_compare.dart`의 `compareVersions(a, b)` 하나만 쓴다.
- 스토어·서버 조회는 각각 5초 안에 끝나야 하고, 실패는 앱을 막지 않는다.
- 시트 카피는 피그마 A-7-1 그대로: 제목 `새 버전이 나왔어요`, 설명 `더 편해진 조각케이크를 만나보세요.\n지금 업데이트할까요?`, 버튼 `나중에` / `업데이트`.
- 커밋 메시지는 한국어, 끝에 `Co-Authored-By: Claude Fable 5.1 <noreply@anthropic.com>`.

## Review Focus

1. iTunes가 `"2.0"`처럼 두 자리 버전을 줄 때 현재 `2.0.0`과 같다고 봐야 한다 → Task 3 테스트 "두 자리 버전은 같은 버전으로 본다".
2. 스토어 조회가 끝나지 않을 때 5초 뒤 `unknown`으로 떨어져야 한다 → Task 3 테스트 "타임아웃이면 unknown".
3. Android가 `updateAvailable`인데 `availableVersionCode`가 null이면 키 없이도 한 번만 띄워야 한다 → Task 3 테스트 "versionCode가 없으면 키 'available'".
4. 선택 시트에서 "업데이트"를 눌러 스토어에 갔다가 설치 없이 돌아오면 다음 실행에 다시 묻지 않아야 한다 → Task 5 테스트 "선택 안내를 닫으면 키를 저장하고 세션 분기로 간다".
5. 서버 조회와 스토어 조회 중 하나가 예외를 던져도 다른 쪽 결과로 판단해야 한다 → Task 5 테스트 "스토어 조회가 실패해도 최소 버전은 본다"(기존 `unknown` 경로로 커버).

---

### Task 1: 도메인 — `StoreUpdateStatus`, `StoreUpdateRepository`, `latestVersion` 제거, prefs 키

**Files:**
- Create: `lib/domain/model/store_update_status.dart`
- Create: `lib/domain/repository/store_update_repository.dart`
- Modify: `lib/domain/model/app_version_info.dart` (`latestVersion` 삭제)
- Modify: `lib/data/dto/min_version_response_dto.dart:20-23` (`latestVersion` 삭제 후 build_runner)
- Modify: `lib/data/repository/app_version_repository_impl.dart:22-26` (`latestVersion` 전달 삭제)
- Modify: `lib/domain/repository/app_prefs_repository.dart`, `lib/data/repository/app_prefs_repository_impl.dart`, `lib/data/data_source/shared_preferences/app_prefs_store.dart`
- Modify: `test/fakes/fake_app_prefs_repository.dart`
- Create: `test/fakes/fake_store_update_repository.dart`

**Interfaces:**
- Produces:
  ```dart
  sealed class StoreUpdateStatus { const StoreUpdateStatus(); }
  class StoreUpdateAvailable extends StoreUpdateStatus { final String versionKey; const StoreUpdateAvailable(this.versionKey); }
  class StoreUpToDate extends StoreUpdateStatus { const StoreUpToDate(); }
  class StoreUpdateUnknown extends StoreUpdateStatus { const StoreUpdateUnknown(); }

  abstract interface class StoreUpdateRepository {
    /// [currentVersion]은 x.y.z. 조회 실패·타임아웃·개발 빌드면 StoreUpdateUnknown.
    Future<StoreUpdateStatus> check(String currentVersion);
  }

  // AppPrefsRepository에 추가
  Future<String?> getLastPromptedStoreVersion();
  Future<void> setLastPromptedStoreVersion(String versionKey);

  // AppPrefsStore에 추가
  Future<String?> getString(String key);
  Future<void> setString(String key, String value);

  // test/fakes/fake_store_update_repository.dart
  class FakeStoreUpdateRepository implements StoreUpdateRepository {
    StoreUpdateStatus status = const StoreUpdateUnknown();
    final List<String> checkedVersions = [];
    Future<StoreUpdateStatus> check(String currentVersion) async { checkedVersions.add(currentVersion); return status; }
  }
  ```

- [ ] **Step 1: `StoreUpdateStatus`와 `StoreUpdateRepository`를 위 시그니처대로 만든다.** sealed class 세 개는 한 파일에 둔다.
- [ ] **Step 2: `AppVersionInfo`에서 `latestVersion` 필드·생성자 인자를 지운다.** DTO에서도 지우고 `dart run build_runner build --delete-conflicting-outputs`를 돌린다. `AppVersionRepositoryImpl.getVersionInfo`의 `latestVersion:` 줄을 지운다.
- [ ] **Step 3: prefs에 스토어 버전키 get/set을 더한다.** `AppPrefsRepositoryImpl`의 키 상수는 `static const String lastPromptedStoreVersionKey = 'last_prompted_store_version';`. `AppPrefsStore`에 `getString`/`setString`을 추가한다. `FakeAppPrefsRepository`에는 `String? lastPromptedStoreVersion;` 필드로 구현한다.
- [ ] **Step 4: `FakeStoreUpdateRepository`를 만든다.**
- [ ] **Step 5: 검증**

Run: `flutter analyze && flutter test`
Expected: 이슈 0개(기존 `avoid_print` info 3개 제외), 기존 테스트 전부 통과.

- [ ] **Step 6: Commit**

```bash
git add lib/domain lib/data test/fakes
git commit -m "feat: 스토어 업데이트 조회 인터페이스를 두고 서버 latestVersion을 뺀다"
```

---

### Task 2: data — iTunes lookup API와 Play 업데이트 API

**Files:**
- Create: `lib/data/data_source/store/app_store_lookup_api.dart`
- Create: `lib/data/data_source/store/app_store_lookup_api_impl.dart`
- Create: `lib/data/data_source/store/play_update_api.dart`
- Create: `lib/data/data_source/store/play_update_api_impl.dart`
- Modify: `pubspec.yaml` (`in_app_update: ^5.0.0` 추가, `flutter pub get`)
- Test: `test/data/data_source/store/app_store_lookup_api_impl_test.dart`

**Interfaces:**
- Produces:
  ```dart
  abstract interface class AppStoreLookupApi {
    /// iTunes lookup의 results[0].version. 결과가 없으면 null. 네트워크 실패는 예외.
    Future<String?> fetchLatestVersion();
  }
  class AppStoreLookupApiImpl implements AppStoreLookupApi {
    AppStoreLookupApiImpl({required Dio dio, String bundleId = AppConfig.bundleId});
  }

  /// in_app_update 결과 중 필요한 둘만
  class PlayUpdateInfo { final bool updateAvailable; final int? availableVersionCode; const PlayUpdateInfo({required this.updateAvailable, this.availableVersionCode}); }
  abstract interface class PlayUpdateApi {
    /// Play에서 설치한 빌드가 아니면 예외.
    Future<PlayUpdateInfo> fetch();
  }
  class PlayUpdateApiImpl implements PlayUpdateApi {}
  ```

- [ ] **Step 1: 실패하는 테스트를 쓴다.** `user_api_impl_test.dart`의 `_FakeAdapter`·`_json` 헬퍼를 복사해 쓴다. Dio는 `Dio(BaseOptions(baseUrl: 'https://itunes.apple.com'))`에 어댑터만 꽂는다.

```dart
test('lookup 결과의 version을 돌려주고 경로·쿼리가 맞다', () async {
  adapter.responder = (_) => _json(200, {'resultCount': 1, 'results': [{'version': '2.1.0'}]});
  expect(await api.fetchLatestVersion(), '2.1.0');
  expect(adapter.requests.single.path, '/kr/lookup');
  expect(adapter.requests.single.queryParameters, {'bundleId': 'com.momeokji.cake'});
});
test('결과가 없으면 null', () async {
  adapter.responder = (_) => _json(200, {'resultCount': 0, 'results': []});
  expect(await api.fetchLatestVersion(), isNull);
});
```

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/data/data_source/store/app_store_lookup_api_impl_test.dart` Expected: 컴파일 실패(클래스 없음).
- [ ] **Step 3: `AppStoreLookupApiImpl.fetchLatestVersion()` 구현.** `GET /kr/lookup`, `queryParameters: {'bundleId': bundleId}`. `results`가 비면 null.
- [ ] **Step 4: `PlayUpdateApiImpl.fetch()` 구현.** `InAppUpdate.checkForUpdate()`의 `updateAvailability == UpdateAvailability.updateAvailable`과 `availableVersionCode`를 `PlayUpdateInfo`로 옮긴다. 테스트는 없다(플러그인 채널이라 Play 빌드에서만 돈다).
- [ ] **Step 5: 통과 확인** — Run: `flutter test test/data/data_source/store` Expected: PASS. `flutter analyze` 이슈 0.
- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock lib/data/data_source/store test/data/data_source/store
git commit -m "feat: iTunes lookup과 Play In-App Updates로 스토어 최신 버전을 묻는 API를 둔다"
```

---

### Task 3: data — `StoreUpdateRepositoryImpl`

**Files:**
- Create: `lib/data/repository/store_update_repository_impl.dart`
- Create: `test/fakes/fake_app_store_lookup_api.dart`, `test/fakes/fake_play_update_api.dart`
- Test: `test/data/repository/store_update_repository_impl_test.dart`

**Interfaces:**
- Consumes: Task 1 `StoreUpdateStatus`, Task 2 `AppStoreLookupApi`·`PlayUpdateApi`
- Produces:
  ```dart
  class StoreUpdateRepositoryImpl implements StoreUpdateRepository {
    StoreUpdateRepositoryImpl({
      required AppStoreLookupApi appStore,
      required PlayUpdateApi play,
      required bool isIOS,
      Duration timeout = const Duration(seconds: 5),
    });
  }
  // Fakes
  class FakeAppStoreLookupApi implements AppStoreLookupApi { String? version; Object? error; Completer<String?>? pending; ... }
  class FakePlayUpdateApi implements PlayUpdateApi { PlayUpdateInfo? info; Object? error; ... }
  ```
  `pending`이 있으면 그 Future를 돌려준다(타임아웃 테스트용). `error`가 있으면 던진다.

- [ ] **Step 1: 실패하는 테스트를 쓴다.**

```dart
group('iOS', () {
  test('스토어가 더 새 버전이면 available(그 버전)', ...);        // version '2.1.0', current '2.0.0' → StoreUpdateAvailable('2.1.0')
  test('같거나 낮으면 upToDate', ...);                           // version '2.0.0' → StoreUpToDate
  test('두 자리 버전은 같은 버전으로 본다', ...);                 // version '2.0', current '2.0.0' → StoreUpToDate
  test('결과 없음·예외면 unknown', ...);                         // version null / error → StoreUpdateUnknown
  test('타임아웃이면 unknown', ...);                              // pending Completer, timeout: Duration(milliseconds: 10) → StoreUpdateUnknown
});
group('Android', () {
  test('updateAvailable이면 available(versionCode)', ...);      // info(available: true, code: 8) → StoreUpdateAvailable('8')
  test('versionCode가 없으면 키 available', ...);                // code null → StoreUpdateAvailable('available')
  test('업데이트 없음이면 upToDate', ...);                        // available: false → StoreUpToDate
  test('예외(개발 빌드)면 unknown', ...);                         // error → StoreUpdateUnknown
});
```

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/data/repository/store_update_repository_impl_test.dart` Expected: 컴파일 실패.
- [ ] **Step 3: 구현.** `check()`는 플랫폼 분기 → 각 호출을 `.timeout(timeout)`으로 감싸고 `try/catch`로 모든 예외를 `StoreUpdateUnknown`으로 바꾼다. 실패는 `AppLogger.error('스토어 버전 조회 실패(무시): $e')`로만 남긴다. iOS 비교는 `compareVersions(currentVersion, latest) < 0`.
- [ ] **Step 4: 통과 확인** — Run: `flutter test test/data/repository/store_update_repository_impl_test.dart` Expected: 9개 PASS.
- [ ] **Step 5: Commit**

```bash
git add lib/data/repository/store_update_repository_impl.dart test/fakes test/data/repository/store_update_repository_impl_test.dart
git commit -m "feat: 스토어 조회 결과를 available/upToDate/unknown으로 정리하는 리포지토리를 만든다"
```

---

### Task 4: DI 등록

**Files:**
- Modify: `lib/config/di.dart:73-86` (api 블록), `:141-143` (repository 블록), `:170-177` (SplashViewModel)

**Interfaces:**
- Consumes: Task 2·3 클래스. `SplashViewModel`의 새 인자 `storeRepo`는 Task 5에서 추가되므로, 이 Task에서는 리포지토리 등록까지만 하고 ViewModel 주입은 Task 5가 한다.

- [ ] **Step 1: iTunes용 Dio를 이름 붙여 등록한다.** `getIt.registerLazySingleton<Dio>(() => Dio(BaseOptions(baseUrl: 'https://itunes.apple.com', connectTimeout: const Duration(seconds: 5), receiveTimeout: const Duration(seconds: 5))), instanceName: 'itunes');` 인터셉터는 붙이지 않는다.
- [ ] **Step 2: `AppStoreLookupApi`, `PlayUpdateApi`, `StoreUpdateRepository`를 lazy singleton으로 등록한다.** `isIOS: Platform.isIOS` (`dart:io`는 이미 import돼 있다).
- [ ] **Step 3: 검증** — Run: `flutter analyze` Expected: 이슈 0.
- [ ] **Step 4: Commit**

```bash
git add lib/config/di.dart
git commit -m "chore: 스토어 업데이트 조회 의존성을 DI에 등록한다"
```

---

### Task 5: `SplashViewModel` — 강제·선택 분기

**Files:**
- Modify: `lib/domain/enum/app_init_state.dart` (`optionalUpdate` 추가)
- Modify: `lib/presentation/splash/splash_view_model.dart`
- Modify: `lib/config/di.dart` (`storeRepo: getIt<StoreUpdateRepository>()`)
- Test: `test/presentation/splash/splash_view_model_test.dart`

**Interfaces:**
- Consumes: Task 1 `StoreUpdateRepository`·prefs 메서드·`FakeStoreUpdateRepository`
- Produces:
  ```dart
  enum AppInitState { initializing, forceUpdate, optionalUpdate, showAccountMigrationNotice, navigateToHome, navigateToLogin }

  SplashViewModel({ ..., required StoreUpdateRepository storeRepo, ... });
  /// 선택 안내를 닫았을 때(업데이트를 눌렀든 나중에를 눌렀든). 키를 저장하고 나머지 초기화를 이어 간다.
  Future<void> dismissOptionalUpdate();
  ```

- [ ] **Step 1: 실패하는 테스트를 쓴다.** `setUp`에 `storeRepo = FakeStoreUpdateRepository()`, `build()`에 `storeRepo: storeRepo` 추가. 기존 "최소 버전보다 낮으면 강제 업데이트" 테스트는 `storeRepo.status = const StoreUpdateAvailable('2.0.0')`를 넣어 유지한다.

```dart
test('최소 버전 미만이고 스토어 조회가 실패하면 그래도 강제', () async {
  versionRepo.currentVersion = '1.1.0';
  versionRepo.info = const AppVersionInfo(minVersion: '2.0.0');
  storeRepo.status = const StoreUpdateUnknown();
  final vm = build(); await settle();
  expect(vm.state, AppInitState.forceUpdate);
});
test('최소 버전 미만이어도 스토어에 받을 게 없으면 강제하지 않는다', () async {
  versionRepo.currentVersion = '1.1.0';
  versionRepo.info = const AppVersionInfo(minVersion: '2.0.0');
  storeRepo.status = const StoreUpToDate();
  final vm = build(); await settle();
  expect(vm.state, AppInitState.navigateToLogin);
});
test('강제가 아니고 스토어에 새 버전이 있으면 선택 안내', () async {
  versionRepo.currentVersion = '2.0.0';
  versionRepo.info = null;
  storeRepo.status = const StoreUpdateAvailable('2.1.0');
  final vm = build(); await settle();
  expect(vm.state, AppInitState.optionalUpdate);
  expect(storeRepo.checkedVersions, ['2.0.0']);
});
test('선택 안내를 닫으면 키를 저장하고 세션 분기로 간다', () async {
  versionRepo.currentVersion = '2.0.0';
  storeRepo.status = const StoreUpdateAvailable('2.1.0');
  authRepo.hasSessionValue = true;
  final vm = build(); await settle();
  await vm.dismissOptionalUpdate();
  expect(prefsRepo.lastPromptedStoreVersion, '2.1.0');
  expect(vm.state, AppInitState.navigateToHome);
  expect(authRepo.registerFcmCallCount, 1);
});
test('같은 스토어 버전은 다시 안내하지 않는다', () async {
  versionRepo.currentVersion = '2.0.0';
  storeRepo.status = const StoreUpdateAvailable('2.1.0');
  prefsRepo.lastPromptedStoreVersion = '2.1.0';
  final vm = build(); await settle();
  expect(vm.state, AppInitState.navigateToLogin);
});
test('스토어가 최신이면 그대로 진행', () async {
  versionRepo.currentVersion = '2.0.0';
  storeRepo.status = const StoreUpToDate();
  final vm = build(); await settle();
  expect(vm.state, AppInitState.navigateToLogin);
});
```

- [ ] **Step 2: 실패 확인** — Run: `flutter test test/presentation/splash/splash_view_model_test.dart` Expected: 컴파일 실패(`storeRepo` 없음).
- [ ] **Step 3: 구현.**
  - `_init`: `current = await getCurrentVersion()` → `Future.wait([getVersionInfo(), storeRepo.check(current)])`. 각 Future는 리포지토리가 이미 예외를 삼키지만, `Future.wait`가 깨지지 않도록 `getVersionInfo()`는 그대로(실패 시 null 반환) 둔다.
  - 강제: `info != null && compareVersions(current, info.minVersion) < 0 && store is! StoreUpToDate`.
  - 선택: `store is StoreUpdateAvailable && await prefsRepo.getLastPromptedStoreVersion() != store.versionKey` → `_pendingStoreVersionKey = store.versionKey`, `_ensureMinimumDelay`, `_set(optionalUpdate)`, return.
  - 기존 2·3단계(레거시 정리, 세션 분기)를 `_continueAfterVersionCheck(DateTime startTime)`로 빼고 `_init`과 `dismissOptionalUpdate`가 둘 다 부른다. `dismissOptionalUpdate`는 먼저 `setLastPromptedStoreVersion(_pendingStoreVersionKey!)`.
  - `di.dart`의 `SplashViewModel` 등록에 `storeRepo: getIt<StoreUpdateRepository>()` 추가.
- [ ] **Step 4: 통과 확인** — Run: `flutter test` Expected: 전부 PASS. 기존 5개 + 새 6개.
- [ ] **Step 5: Commit**

```bash
git add lib/domain/enum/app_init_state.dart lib/presentation/splash/splash_view_model.dart lib/config/di.dart test/presentation/splash/splash_view_model_test.dart
git commit -m "feat: 스플래시가 서버 최소 버전과 스토어 최신 버전을 함께 보고 강제·선택 업데이트를 가른다"
```

---

### Task 6: `SplashScreen` — 선택 업데이트 시트 (피그마 A-7-1)

**Files:**
- Modify: `lib/presentation/splash/splash_screen.dart:22-56`

**Interfaces:**
- Consumes: Task 5 `AppInitState.optionalUpdate`, `dismissOptionalUpdate()`, 기존 `openStore()`

- [ ] **Step 1: `_handle`의 switch에 `case AppInitState.optionalUpdate: _showOptionalUpdateSheet(viewModel);`를 추가한다.**
- [ ] **Step 2: `_showOptionalUpdateSheet` 구현.** 기존 `_showUpdateSheet`와 같은 카피·`BrandMark`에 `secondaryLabel: '나중에'`, `isDismissible: true`. 결과가 true면 `openStore()`. 어느 쪽이든 끝나면 `dismissOptionalUpdate()` (mounted 확인 후).
- [ ] **Step 3: 수동 확인.** iOS 시뮬레이터에서 `flutter run --dart-define-from-file=$HOME/development/keys/cake-social-login.json`. 스토어 1.0.0 < 현재 2.0.0이라 시트는 안 뜨고 바로 진행돼야 한다. 선택 시트는 `pubspec.yaml` 버전을 잠깐 `0.9.0+7`로 낮춰 실행해 A-7-1과 같은지 본 뒤 되돌린다.
- [ ] **Step 4: 검증** — Run: `flutter analyze && flutter test` Expected: 이슈 0, 전부 PASS.
- [ ] **Step 5: Commit**

```bash
git add lib/presentation/splash/splash_screen.dart
git commit -m "feat: 선택 업데이트 안내 시트를 피그마 A-7-1대로 띄운다"
```

---

### Task 7: 문서

**Files:**
- Modify: `CLAUDE.md` "도메인 개념" 또는 "함정" 절

- [ ] **Step 1: CLAUDE.md에 한 항목 추가.** 내용: 업데이트 판단은 서버 `GET /app/min-version`의 `minVersion`(③)과 앱이 직접 묻는 스토어 최신 버전(② iOS iTunes lookup, Android In-App Updates)을 함께 본다. 강제는 ① < ③ 이고 스토어에 받을 게 있을 때(스토어 조회 실패면 ③만). 선택은 스토어 버전마다 한 번. 서버 `latestVersion`은 쓰지 않는다. 개발 빌드는 Android 스토어 조회가 실패해 `unknown`으로 떨어진다.
- [ ] **Step 2: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: 업데이트 판단 규칙(서버 최소 버전 + 스토어 최신 버전)을 적는다"
```
