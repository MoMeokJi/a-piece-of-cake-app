import 'package:cake/ui/common_components/cake_avatar.dart';
import 'package:flutter/material.dart';

/// 피그마 Brand Mark: 그라데이션 원 + 케이크 조각 (앱 아이콘 미니 버전).
/// 안내 시트(하루 한도 A-2-2·업데이트 A-7-1·계정 변경 A-7-2)의 비주얼. 기본 64, 케이크는 원의 53%.
/// 배경·케이크 위치 규칙은 [CakeAvatar]와 같다.
class BrandMark extends StatelessWidget {
  final double size;

  const BrandMark({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return CakeAvatar(size: size, cakeRatio: 0.5312);
  }
}
