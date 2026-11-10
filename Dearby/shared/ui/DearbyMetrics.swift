import CoreGraphics

/// 여백과 모서리(시안 "여백", "배지와 모서리"). 줄 높이·카드 안쪽 여백처럼 시안에서 값이 둘로 적힌 것은
/// 그것을 쓰는 화면이 정할 때까지 여기에 두지 않는다.
enum DearbyMetrics {
  /// 모든 화면 좌우 여백
  static let screenHorizontal: CGFloat = 24
  /// 섹션 사이
  static let sectionSpacing: CGFloat = 28
}

/// 모서리: 배지는 모두 캡슐이고(`Capsule`) 버튼도 캡슐이다
enum DearbyRadius {
  /// 작은 마크
  static let mark: CGFloat = 6
  /// 썸네일·메뉴(캡슐이 아닌 버튼)
  static let control: CGFloat = 12
  /// 커버·배너·카드
  static let card: CGFloat = 20
}
