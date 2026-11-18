import 'package:cake/data/data_source/shared_preferences/app_prefs_store.dart';
import 'package:cake/data/repository/app_prefs_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppPrefsRepositoryImpl repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = AppPrefsRepositoryImpl(AppPrefsStore());
  });

  test('마지막으로 안내한 스토어 버전키는 처음엔 null', () async {
    expect(await repo.getLastPromptedStoreVersion(), isNull);
  });

  test('스토어 버전키를 저장하면 다시 읽힌다', () async {
    await repo.setLastPromptedStoreVersion('2.1.0');
    expect(await repo.getLastPromptedStoreVersion(), '2.1.0');
  });
}
