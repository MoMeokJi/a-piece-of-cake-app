import 'package:cake/domain/model/terms_item.dart';
import 'package:cake/presentation/login/components/terms_sheet.dart';
import 'package:cake/ui/common_components/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _aiTitle = 'AI 일기 생성을 위한 개인정보 국외 이전 동의';

const _terms = [
  TermsItem(id: 11, title: '서비스 이용약관', required: true, contentPath: '/terms'),
  TermsItem(
    id: 12,
    title: '개인정보 수집 및 이용',
    required: true,
    contentPath: '/privacy',
  ),
  TermsItem(
    id: 13,
    title: _aiTitle,
    required: true,
    contentPath: '/ai-consent',
  ),
  TermsItem(id: 14, title: '기록 알림 받기', required: false),
];

void main() {
  /// 시트를 띄우고, 닫힐 때 돌려준 값을 [result]에 담는다.
  Future<List<Object?>> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final result = <Object?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async =>
                  result.add(await TermsSheet.show(context, _terms)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return result;
  }

  bool startEnabled(WidgetTester tester) => tester
      .widget<AppButton>(find.widgetWithText(AppButton, '동의하고 시작하기'))
      .enabled;

  Finder row(String title, {required bool required}) =>
      find.text('${required ? '[필수]' : '[선택]'} $title', findRichText: true);

  testWidgets('서버 순서대로 그리고 required로 접두어를 붙인다', (tester) async {
    await open(tester);

    final tops = [
      row('서비스 이용약관', required: true),
      row('개인정보 수집 및 이용', required: true),
      row(_aiTitle, required: true),
      row('기록 알림 받기', required: false),
    ].map((f) => tester.getTopLeft(f).dy).toList();

    expect(tops, [...tops]..sort());
    expect(find.bySemanticsLabel('$_aiTitle 보기'), findsOneWidget);
    expect(find.bySemanticsLabel('기록 알림 받기 보기'), findsNothing);
  });

  testWidgets('필수 항목을 모두 체크해야 버튼이 켜지고, 체크한 id만 돌려준다', (tester) async {
    final result = await open(tester);
    expect(startEnabled(tester), isFalse);

    await tester.tap(row('서비스 이용약관', required: true));
    await tester.tap(row('개인정보 수집 및 이용', required: true));
    await tester.pump();
    expect(startEnabled(tester), isFalse, reason: '필수 하나가 남았다');

    await tester.tap(row(_aiTitle, required: true));
    await tester.pump();
    expect(startEnabled(tester), isTrue);

    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();
    expect(result, [
      [11, 12, 13],
    ]);
  });

  testWidgets('전체 동의는 선택 항목까지 체크하고, 하나를 풀면 전체 동의도 풀린다', (tester) async {
    final result = await open(tester);

    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();
    expect(startEnabled(tester), isTrue);

    await tester.tap(row('기록 알림 받기', required: false));
    await tester.pump();
    // 전체 동의가 풀렸으므로 다시 누르면 전부 체크된다.
    await tester.tap(find.text('전체 동의하기'));
    await tester.pump();

    await tester.tap(find.text('동의하고 시작하기'));
    await tester.pumpAndSettle();
    expect(result, [
      [11, 12, 13, 14],
    ]);
  });

  testWidgets('긴 제목은 잘리지 않고 줄바꿈된다 (iPhone SE 너비)', (tester) async {
    await open(tester, size: const Size(320, 568));

    final longRow = tester.getSize(row(_aiTitle, required: true));
    final shortRow = tester.getSize(row('서비스 이용약관', required: true));
    expect(longRow.height, greaterThan(shortRow.height));
    expect(tester.takeException(), isNull);
  });

  testWidgets('화면이 낮아도 넘치지 않고 버튼이 화면 안에 남는다', (tester) async {
    await open(tester, size: const Size(320, 400));

    expect(tester.takeException(), isNull);
    final button = tester.getRect(find.widgetWithText(AppButton, '동의하고 시작하기'));
    expect(button.bottom, lessThanOrEqualTo(400));
  });
}
