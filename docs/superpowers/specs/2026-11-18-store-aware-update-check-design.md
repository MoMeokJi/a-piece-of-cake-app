# 스토어 기반 업데이트 체크 설계

2026-11-18. 서버 팀 "[앱팀] 앱 버전 체크 방식 안내"에 맞춘다.

## 의도

앱 시작 때 ① 내 버전, ② 스토어 최신 버전, ③ 서버 최소 지원 버전을 모아 강제·선택 업데이트를
판단한다. 체크가 없는 버전이 퍼지면 나중에 막을 수 없으므로 2.0.0에 반드시 들어간다.

## 목표

- 강제: ① < ③ 이고 스토어에 받을 업데이트가 있을 때. 닫을 수 없는 시트, 스토어로 보낸다.
  스토어 조회가 실패하면 ③만 보고 판단한다(① < ③ 이면 강제). 스토어가 "업데이트 없음"이면
  강제하지 않는다(출시 전 minVersion·iTunes 캐시로 갇히는 것 방지).
- 선택: 강제가 아니고 스토어에 ①보다 새 버전이 있을 때. 닫을 수 있는 시트. **스토어 버전마다
  한 번만** 띄운다.
- 서버 호출 실패·타임아웃·플랫폼 값 null이면 강제 없이 진행한다.

## 안 하는 것

- Play In-App Updates의 자체 UI(flexible/immediate). 가용 여부만 묻는다.
- 서버 `latestVersion`. 무시하고 모델에서 뺀다.

## 제약

- 아키텍처 규칙(`test/architecture_test.dart`): domain은 외부 패키지 의존 없음, presentation은
  리포지토리만 본다.
- Android In-App Updates는 Play에서 설치한 빌드에서만 동작한다. 개발 빌드는 조회 실패로 처리된다.
- iOS iTunes lookup은 출시 직후 몇 시간 옛 버전을 줄 수 있다.
- 디자인은 피그마 A-7-1 "업데이트 안내"(브랜드 마크 + 나중에/업데이트). 강제는 "나중에"를 뺀다.

## 방식

| | 내용 | 결과 |
| --- | --- | --- |
| A | `in_app_update`로 Android 가용 여부, iOS는 iTunes lookup. 안내는 우리 `ConfirmSheet` | **채택** — 두 플랫폼 UI 통일 |
| B | Android는 Play flexible update UI | 플랫폼마다 생김새가 달라 탈락 |
| C | 서버 값만 사용 | 안내문 위반 |

## 구조

- domain
  - `StoreUpdateRepository.check()` → `StoreUpdateStatus`: `available(versionKey)` / `upToDate` / `unknown`
  - `AppVersionInfo`에서 `latestVersion` 제거
  - `AppPrefsRepository`에 마지막으로 선택 안내를 띄운 스토어 버전키 get/set
- data
  - iOS: 인터셉터 없는 별도 Dio로 `https://itunes.apple.com/kr/lookup?bundleId=…`, `version`을
    ①과 `compareVersions`로 비교. 5초 타임아웃. 결과 없음·실패 → `unknown`
  - Android: `in_app_update.checkForUpdate()`의 `updateAvailability`. 버전키는 `availableVersionCode`.
    실패 → `unknown`
- presentation
  - `SplashViewModel`: 서버·스토어를 동시에 조회. 분기 순서: 강제 → 선택(키가 마지막 키와 다를 때) → 통과.
    선택 시트를 닫으면 키를 저장하고 기존 세션 분기로 진행
  - `AppInitState.optionalUpdate` 추가. `SplashScreen`은 A-7-1 시트(`secondaryLabel: '나중에'`, 닫기 가능)
- 테스트: `SplashViewModel` 분기 — 강제 / 스토어 "없음"이라 강제 안 함 / 스토어 실패라 강제 /
  선택 / 같은 키 재노출 안 함 / 통과. `StoreUpdateRepositoryImpl`의 iOS 응답 파싱.

## 정한 것

- 선택 시트는 스플래시에서 띄운다(강제와 같은 자리).
- 서버 `storeUrl`이 null이면 `AppConfig.iosAppId`·Play 링크로 간다.
- 선택 노출 빈도는 "스토어 버전마다 한 번"(사용자 선택).

## 빌더에게 맡기는 것

- 클래스·파일 이름, Fake 구성, Dio 인스턴스 생성 위치(`di.dart`).
