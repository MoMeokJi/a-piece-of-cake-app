import 'dart:math' as math;

import 'package:cake/ui/style/app_assets.dart';
import 'package:cake/ui/style/color_config.dart';
import 'package:cake/ui/style/text_config.dart';
import 'package:flutter/material.dart';

/// 홈 헤더. 워드마크 없이 인사말 + 배경 케이크.
///
/// 피그마 Home Header Expanded(172)는 상태바 44를 포함한 높이다.
/// 앱에서는 상태바를 [topInset](`MediaQuery.paddingOf(context).top`)으로 받고 그 아래만 그린다.
///
/// 시안과 다르게 맞춘 점:
/// - 배경(그라데이션·케이크)은 캘린더·리스트가 똑같이 Expanded 배경을 쓴다.
///   리스트에서는 시트가 더 위까지 올라와 배경을 덮을 뿐이라, 탭을 바꿔도 배경이 그대로다.
/// - 실기기에는 상태바에 시계·아이콘이 있어 시안 값(12)이면 문구가 붙어 보인다.
///   그래서 문구는 상태바 아래 [_greetingTop](24)에서 시작하고 케이크도 같은 만큼 내린다.
/// - 시트 위치는 [contentHeight]. 문구 아래 [_expandedSheetGap]·[_collapsedSheetGap] 뒤에서 시작한다
///   (시트가 헤더를 20 덮는다).
/// 배경 케이크 둘은 하나의 Stack으로 묶어 통째로 Opacity 0.45를 준다.
class HomeHeader extends StatelessWidget {
  final bool expanded;
  final String? greeting;
  final double topInset;

  const HomeHeader({
    super.key,
    required this.expanded,
    this.greeting,
    this.topInset = 0,
  });

  static const double _greetingTop = 24;
  static const double _lineHeight = 28; // TextConfig.titleM
  static const double _sheetOverlap = 20;
  static const double _expandedSheetGap = 28;
  static const double _collapsedSheetGap = 16;

  /// 케이크를 시안 위치에서 아래로 옮기는 양 (문구를 시안보다 내린 만큼).
  static const double _decoShift = 12;

  /// 피그마 프레임에 포함된 상태바 높이. 피그마 y값에서 이만큼 뺀다.
  static const double _figmaStatusBar = 44;
  static const String collapsedGreeting = '오늘은 어떤 하루였나요?';

  static String _text({required bool expanded, String? greeting}) =>
      expanded ? (greeting ?? collapsedGreeting) : collapsedGreeting;

  static int _lineCount(String text) => '\n'.allMatches(text).length + 1;

  /// 상태바 아래에서 시트가 시작하는 위치 + 시트가 덮는 20. 홈 화면이 시트를 여기에 둔다.
  /// 전체 높이는 여기에 [topInset]을 더한 값.
  static double contentHeight({required bool expanded, String? greeting}) {
    final lines = _lineCount(_text(expanded: expanded, greeting: greeting));
    final gap = expanded ? _expandedSheetGap : _collapsedSheetGap;
    return _greetingTop + lines * _lineHeight + gap + _sheetOverlap;
  }

  @override
  Widget build(BuildContext context) {
    // 배경은 두 탭 모두 캘린더 높이로 그린다. 리스트는 시트가 그 위를 더 덮는다.
    final height = contentHeight(expanded: true, greeting: greeting) + topInset;
    final width = MediaQuery.sizeOf(context).width;
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: AppGradients.header(size: Size(width, height)),
      ),
      clipBehavior: Clip.hardEdge,
      child: Stack(
        children: [
          Positioned(
            top: topInset + _decoShift,
            left: 0,
            right: 0,
            bottom: 0,
            child: const Opacity(opacity: 0.45, child: _Deco()),
          ),
          Positioned(
            left: 20,
            top: topInset + _greetingTop,
            child: Text(
              _text(expanded: expanded, greeting: greeting),
              style: TextConfig.titleM.copyWith(color: ColorConfig.textOnDark),
            ),
          ),
        ],
      ),
    );
  }
}

/// 배경 케이크 두 개. 피그마 Expanded Deco 그룹(390 기준)의 회전 박스 위치를 오른쪽 기준으로 옮기고,
/// y는 피그마 값에서 상태바 44를 뺀다 (상태바 영역으로 올라가 잘린다).
class _Deco extends StatelessWidget {
  const _Deco();

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          // 박스 118.6 @ (207.21, 10)
          right: 390 - 207.21 - 118.6,
          top: 10 - HomeHeader._figmaStatusBar,
          child: _Rotated(
            boxWidth: 118.6,
            boxHeight: 118.6,
            angleDeg: 12,
            child: Image.asset(
              AppImages.cake3dBlueberry,
              width: 100,
              height: 100,
            ),
          ),
        ),
        Positioned(
          // 박스 152.92×163.6 @ (294, 7.58)
          right: 390 - 294 - 152.92,
          top: 7.58 - HomeHeader._figmaStatusBar,
          child: _Rotated(
            boxWidth: 152.92,
            boxHeight: 163.6,
            angleDeg: -6,
            child: Image.asset(
              AppImages.cake3dStrawberry,
              width: 138,
              height: 150,
            ),
          ),
        ),
      ],
    );
  }
}

/// 피그마가 내보내는 "회전된 요소의 바운딩 박스" 안에 자식을 가운데 두고 돌린다.
class _Rotated extends StatelessWidget {
  final double boxWidth;
  final double boxHeight;
  final double angleDeg;
  final Widget child;

  const _Rotated({
    required this.boxWidth,
    required this.boxHeight,
    required this.angleDeg,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: boxWidth,
      height: boxHeight,
      child: Center(
        child: Transform.rotate(angle: angleDeg * math.pi / 180, child: child),
      ),
    );
  }
}
