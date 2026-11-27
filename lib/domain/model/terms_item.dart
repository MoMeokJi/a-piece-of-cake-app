/// `GET /auth/terms`의 한 항목. 약관 시트는 받은 순서대로 그리고 종류별로 분기하지 않는다.
/// [id]는 약관이 개정되면 바뀌므로 앱에 박아두지 않는다.
class TermsItem {
  final int id;
  final String title;
  final bool required;

  /// API 기본 주소 기준 경로(`/terms` 등). null이면 본문 보기가 없는 항목.
  final String? contentPath;

  const TermsItem({
    required this.id,
    required this.title,
    required this.required,
    this.contentPath,
  });
}
