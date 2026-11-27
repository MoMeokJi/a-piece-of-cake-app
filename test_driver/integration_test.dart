import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// 실기기 스모크 테스트의 스크린샷을 build/screenshots/ 에 남긴다.
Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final file = File('build/screenshots/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(bytes);
    return true;
  },
);
