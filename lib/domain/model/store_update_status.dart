/// 스토어(App Store / Play)에 내 버전보다 새 빌드가 있는지.
sealed class StoreUpdateStatus {
  const StoreUpdateStatus();
}

/// 받을 업데이트가 있다. [versionKey]는 iOS면 x.y.z, Android면 versionCode 문자열
/// (없으면 'available'). 선택 안내를 "스토어 버전마다 한 번"만 띄우는 키로 쓴다.
class StoreUpdateAvailable extends StoreUpdateStatus {
  final String versionKey;
  const StoreUpdateAvailable(this.versionKey);
}

/// 스토어가 "업데이트 없음"이라고 답했다.
class StoreUpToDate extends StoreUpdateStatus {
  const StoreUpToDate();
}

/// 조회 실패·타임아웃·개발 빌드. 서버 최소 버전만 보고 판단한다.
class StoreUpdateUnknown extends StoreUpdateStatus {
  const StoreUpdateUnknown();
}
