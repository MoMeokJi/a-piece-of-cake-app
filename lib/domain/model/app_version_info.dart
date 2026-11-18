/// `GET /app/min-version`의 내 플랫폼 항목. 서버에 등록되지 않은 플랫폼이면 null이 온다.
/// 스토어 최신 버전은 서버가 아니라 앱이 직접 묻는다 (StoreUpdateRepository).
class AppVersionInfo {
  final String minVersion;
  final String? storeUrl;

  const AppVersionInfo({required this.minVersion, this.storeUrl});
}
