import CoreGraphics

/// 여백과 모서리(웹 디자인 시스템 `styles.css`의 값). 줄 높이·카드 안쪽 여백처럼 화면마다 다른 값은
/// 그것을 쓰는 화면이 정할 때까지 여기에 두지 않는다.
enum DearbyMetrics {
  /// 모든 화면 좌우 여백
  static let screenHorizontal: CGFloat = 24
  /// 섹션 사이
  static let sectionSpacing: CGFloat = 28
}

/// 모서리(웹 `--radius-*`). 버튼은 캡슐이 아니다: 기본 12(`control`), 고정 CTA 14(`cta`).
/// 캡슐(`Capsule`)은 로그인 버튼 · 배지와 칩 · 작은 버튼과 아이콘 버튼에만 쓴다
enum DearbyRadius {
  /// sm 6: 작은 마크
  static let mark: CGFloat = 6
  /// md 12: 썸네일 · 버튼 · 메뉴 · 목록 묶음
  static let control: CGFloat = 12
  /// 높이 52인 고정 CTA(웹 Button `lg`)
  static let cta: CGFloat = 14
  /// lg 16: 섹션 카드
  static let section: CGFloat = 16
  /// xl 20: 커버 · 배너 · 카드
  static let card: CGFloat = 20
}
