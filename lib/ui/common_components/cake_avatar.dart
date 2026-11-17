import 'package:cake/ui/style/app_assets.dart';
import 'package:cake/ui/style/color_config.dart';
import 'package:flutter/material.dart';

/// 앱 아이콘과 같은 대각선 그라데이션 원 위에 케이크 조각.
/// 문답 봇 아바타 (피그마 Bot Avatar 36, 케이크 18). [BrandMark]도 이 위젯으로 그린다.
///
/// 케이크는 앱 아이콘과 같은 시각적 중앙 정렬: 원 중앙에서 케이크 높이의 8.5%만큼 위,
/// 너비의 1.5%만큼 왼쪽. 크기는 [cakeRatio]로만 정하고 위치 보정은 크기에 넣지 않는다.
class CakeAvatar extends StatelessWidget {
  /// 원 중앙 기준 케이크 이동량 (케이크 너비·높이 대비 비율)
  static const double _shiftLeftRatio = 0.015;
  static const double _shiftUpRatio = 0.085;

  final double size;

  /// 원 지름 대비 케이크 한 변 길이
  final double cakeRatio;

  const CakeAvatar({super.key, this.size = 36, this.cakeRatio = 18 / 36});

  @override
  Widget build(BuildContext context) {
    final cake = size * cakeRatio;
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppGradients.mark,
      ),
      alignment: Alignment.center,
      child: Transform.translate(
        offset: Offset(-cake * _shiftLeftRatio, -cake * _shiftUpRatio),
        child: Image.asset(
          AppImages.cakeSlice,
          width: cake,
          height: cake,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
