import 'dart:async';

import 'package:cake/data/data_source/store/play_update_api.dart';
import 'package:cake/data/repository/store_update_repository_impl.dart';
import 'package:cake/domain/model/store_update_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_app_store_lookup_api.dart';
import '../../fakes/fake_play_update_api.dart';

void main() {
  late FakeAppStoreLookupApi appStore;
  late FakePlayUpdateApi play;

  setUp(() {
    appStore = FakeAppStoreLookupApi();
    play = FakePlayUpdateApi();
  });

  StoreUpdateRepositoryImpl build({
    required bool isIOS,
    Duration timeout = const Duration(seconds: 5),
  }) => StoreUpdateRepositoryImpl(
    appStore: appStore,
    play: play,
    isIOS: isIOS,
    timeout: timeout,
  );

  group('iOS', () {
    test('스토어가 더 새 버전이면 available(그 버전)', () async {
      appStore.version = '2.1.0';
      final result = await build(isIOS: true).check('2.0.0');
      expect(result, isA<StoreUpdateAvailable>());
      expect((result as StoreUpdateAvailable).versionKey, '2.1.0');
    });

    test('같거나 낮으면 upToDate', () async {
      appStore.version = '2.0.0';
      expect(await build(isIOS: true).check('2.0.0'), isA<StoreUpToDate>());
      appStore.version = '1.9.0';
      expect(await build(isIOS: true).check('2.0.0'), isA<StoreUpToDate>());
    });

    test('두 자리 버전은 같은 버전으로 본다', () async {
      appStore.version = '2.0';
      expect(await build(isIOS: true).check('2.0.0'), isA<StoreUpToDate>());
    });

    test('결과 없음·예외면 unknown', () async {
      appStore.version = null;
      expect(
        await build(isIOS: true).check('2.0.0'),
        isA<StoreUpdateUnknown>(),
      );
      appStore.error = Exception('network');
      expect(
        await build(isIOS: true).check('2.0.0'),
        isA<StoreUpdateUnknown>(),
      );
    });

    test('타임아웃이면 unknown', () async {
      appStore.pending = Completer<String?>();
      final result = await build(
        isIOS: true,
        timeout: const Duration(milliseconds: 10),
      ).check('2.0.0');
      expect(result, isA<StoreUpdateUnknown>());
    });
  });

  group('Android', () {
    test('updateAvailable이면 available(versionCode)', () async {
      play.info = const PlayUpdateInfo(
        updateAvailable: true,
        availableVersionCode: 8,
      );
      final result = await build(isIOS: false).check('2.0.0');
      expect(result, isA<StoreUpdateAvailable>());
      expect((result as StoreUpdateAvailable).versionKey, '8');
    });

    test('versionCode가 없으면 키 available', () async {
      play.info = const PlayUpdateInfo(updateAvailable: true);
      final result = await build(isIOS: false).check('2.0.0');
      expect((result as StoreUpdateAvailable).versionKey, 'available');
    });

    test('업데이트 없음이면 upToDate', () async {
      play.info = const PlayUpdateInfo(updateAvailable: false);
      expect(await build(isIOS: false).check('2.0.0'), isA<StoreUpToDate>());
    });

    test('예외(개발 빌드)면 unknown', () async {
      play.error = Exception('not installed from Play');
      expect(
        await build(isIOS: false).check('2.0.0'),
        isA<StoreUpdateUnknown>(),
      );
    });
  });
}
