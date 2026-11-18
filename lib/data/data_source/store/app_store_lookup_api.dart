abstract interface class AppStoreLookupApi {
  /// iTunes lookup의 `results[0].version`(x.y.z). 결과가 없으면 null. 네트워크 실패는 예외.
  /// 출시 직후 몇 시간은 옛 버전이 올 수 있다.
  Future<String?> fetchLatestVersion();
}
