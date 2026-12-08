import 'package:cake/main.dart' as app;
import 'package:cake/presentation/diary_detail/diary_detail_screen.dart';
import 'package:cake/presentation/login/login_screen.dart';
import 'package:cake/ui/common_components/bottom_nav.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// 실기기 스모크: 이미 로그인된 기기에서 자유 일기를 하나 써서 상세까지 간다.
/// 실서버에 일기가 실제로 하나 남는다.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    '자유 일기를 써서 상세 화면까지 간다',
    (tester) async {
      // main()이 FlutterError.onError를 Crashlytics로 바꾸는데, flutter_test는
      // 자기 핸들러가 그대로인지 검사한다. 대기 루프마다 되돌린다.
      _testOnError = FlutterError.onError;
      app.main();

      await _waitForAny(tester, [
        find.byType(WriteFab),
        find.byType(LoginScreen),
      ], timeout: const Duration(seconds: 40));
      await binding.takeScreenshot('01_after_splash');
      expect(find.byType(WriteFab), findsOneWidget,
          reason: '로그인 화면이 떴다. 세션이 없어 일기 쓰기까지 못 간다');

      await tester.tap(find.byType(WriteFab));
      await _waitFor(tester, find.text('자유 일기'));
      // 시트가 올라오는 애니메이션이 끝난 뒤 눌러야 좌표가 화면 안에 들어온다.
      await tester.pump(const Duration(milliseconds: 800));
      await binding.takeScreenshot('02_write_type_sheet');
      await tester.tap(find.text('자유 일기').first);

      await _waitFor(tester, find.byType(TextField));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.tap(find.byType(TextField));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.enterText(find.byType(TextField), _diaryText);
      await tester.pump(const Duration(milliseconds: 300));
      await binding.takeScreenshot('03_typed');

      await tester.tap(find.text('완성하기'));
      await _waitFor(tester, find.byType(DiaryDetailScreen),
          timeout: const Duration(seconds: 90));
      await tester.pump(const Duration(seconds: 2));
      await binding.takeScreenshot('04_detail');
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

/// 쓸 일기 본문. 심사용 계정처럼 남에게 보일 일기를 쓸 때는
/// `--dart-define=SMOKE_DIARY_TEXT=...`로 바꾼다.
const _diaryText = String.fromEnvironment(
  'SMOKE_DIARY_TEXT',
  defaultValue: '조각케이크 2.0.0 출시 전 실기기 테스트 일기예요. '
      '서버 통신이 잘 되는지 확인하려고 적어 봅니다. 오늘도 수고했어요!',
);

FlutterExceptionHandler? _testOnError;

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 20),
}) async {
  await _waitForAny(tester, [finder], timeout: timeout);
}

Future<Finder> _waitForAny(
  WidgetTester tester,
  List<Finder> finders, {
  required Duration timeout,
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    FlutterError.onError = _testOnError;
    await tester.pump(const Duration(milliseconds: 250));
    for (final f in finders) {
      if (f.evaluate().isNotEmpty) return f;
    }
  }
  throw TestFailure('${timeout.inSeconds}초 안에 나타나지 않음: $finders');
}
