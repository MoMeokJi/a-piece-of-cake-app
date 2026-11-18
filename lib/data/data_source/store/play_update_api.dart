/// Play In-App Updates 결과 중 판단에 필요한 둘만.
class PlayUpdateInfo {
  final bool updateAvailable;
  final int? availableVersionCode;

  const PlayUpdateInfo({
    required this.updateAvailable,
    this.availableVersionCode,
  });
}

abstract interface class PlayUpdateApi {
  /// Play 스토어에서 설치한 빌드가 아니면(개발 빌드 등) 예외.
  Future<PlayUpdateInfo> fetch();
}
