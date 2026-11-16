import SwiftUI

/// 글자 계층(웹 디자인 시스템 `--text-*`, 모두 Pretendard). 같은 역할은 늘 같은 계층이고 새 크기를 만들지 않는다.
/// 탭 막대 라벨과 상태 표시줄은 시스템 기본이라 여기에 없다.
/// 글자 크기는 `relativeTo`로 Dynamic Type에 따라 함께 커진다.
/// 웹의 display(34/800)는 쓰는 화면이 아직 없고 800 굵기 글꼴 파일도 넣지 않아 여기에 없다
enum DearbyTextStyle {
  /// 화면 제목 26/700, 줄 높이 1.22: 상세·프로그램·조직 이름
  case title
  /// 섹션 제목 22/700, 줄 높이 1.25: 홈 묶음 제목, 내 활동 월
  case section
  /// 소제목·행 제목 17/600, 줄 높이 1.28: 날짜 머리글, 활동명·프로그램명, 고정 CTA
  case headline
  /// 입력 · 목록 줄 17/400, 줄 높이 1.4(웹 body-lg): 설정류 줄 제목, 입력 칸
  case bodyLarge
  /// 행 안 제목 15/600, 줄 높이 1.6: 카드 섹션 이름, 일정 행 제목, 타임라인 제목
  case innerTitle
  /// 본문 15/400, 줄 높이 1.6: 소개, 경로, 메뉴 항목, 자격
  case body
  /// 보조 13/400, 줄 높이 1.4: 조직 줄, 메타 줄, 날짜·시각, 안내
  case caption
  /// 컨트롤 라벨 13/600, 줄 높이 1.4: 작은 버튼·칩·링크
  case controlLabel
  /// 배지 12/700, 줄 높이 1: D-day, 상태, 상태 글리프 줄
  case badge
  /// 마이크로 11/400, 줄 높이 1.2: 트랙 이름
  case micro
  /// 마이크로 11/600: 종류 라벨
  case microSemibold
  /// 마이크로 11/700: 현재 단계·진행 일수·알림 수
  case microBold

  fileprivate var fontName: String {
    switch self {
    case .title, .section, .badge, .microBold: "Pretendard-Bold"
    case .headline, .innerTitle, .controlLabel, .microSemibold: "Pretendard-SemiBold"
    case .bodyLarge, .body, .caption, .micro: "Pretendard-Regular"
    }
  }

  fileprivate var size: CGFloat {
    switch self {
    case .title: 26
    case .section: 22
    case .headline, .bodyLarge: 17
    case .innerTitle, .body: 15
    case .caption, .controlLabel: 13
    case .badge: 12
    case .micro, .microSemibold, .microBold: 11
    }
  }

  /// 웹의 줄 높이(글자 크기의 배수)
  fileprivate var lineHeight: CGFloat {
    switch self {
    case .title: 1.22
    case .section: 1.25
    case .headline: 1.28
    case .bodyLarge, .caption, .controlLabel: 1.4
    case .innerTitle, .body: 1.6
    case .badge: 1
    case .micro, .microSemibold, .microBold: 1.2
    }
  }

  /// Pretendard가 스스로 잡는 줄 높이(올림 0.952 + 내림 0.241, 줄 간격 0). 글꼴 파일에서 잰 값이다
  private static let naturalLineHeight: CGFloat = 1.193

  /// 줄과 줄 사이에 더할 간격: 웹 줄 높이에서 글꼴의 줄 높이를 뺀 만큼(기본 글자 크기 기준).
  /// 글꼴의 줄 높이가 더 크면(배지 · 마이크로) 0이다
  fileprivate var lineSpacing: CGFloat {
    max(0, size * (lineHeight - Self.naturalLineHeight))
  }

  /// Dynamic Type 배율을 따라갈 기준 시스템 스타일
  fileprivate var relativeTo: Font.TextStyle {
    switch self {
    case .title: .title
    case .section: .title2
    case .headline: .headline
    case .bodyLarge: .body
    case .innerTitle, .body: .subheadline
    case .caption, .controlLabel: .footnote
    case .badge: .caption
    case .micro, .microSemibold, .microBold: .caption2
    }
  }
}

extension Font {
  /// 글꼴만 필요한 곳(`Text` 이어 붙이기, 조건으로 계층을 고르는 곳)에서 쓴다. 보통은 `dearbyText(_:)`를 쓴다
  static func dearby(_ style: DearbyTextStyle) -> Font {
    .custom(style.fontName, size: style.size, relativeTo: style.relativeTo)
  }
}

extension View {
  /// `Text("활동명").dearbyText(.headline)`처럼 쓴다: 글꼴과 함께 웹 줄 높이에 맞춘 줄 간격을 준다.
  /// 줄 간격은 여러 줄일 때 줄 사이에만 더해지고(한 줄의 높이는 그대로), Dynamic Type 배율을 함께 따른다.
  /// 묶음(`Form` · `List`)에 붙이면 그 안에서 계층을 따로 주지 않은 글의 기본이 된다
  func dearbyText(_ style: DearbyTextStyle) -> some View {
    modifier(DearbyTextModifier(style: style))
  }
}

private struct DearbyTextModifier: ViewModifier {
  let style: DearbyTextStyle
  @ScaledMetric private var lineSpacing: CGFloat

  init(style: DearbyTextStyle) {
    self.style = style
    _lineSpacing = ScaledMetric(wrappedValue: style.lineSpacing, relativeTo: style.relativeTo)
  }

  func body(content: Content) -> some View {
    content
      .font(.dearby(style))
      .lineSpacing(lineSpacing)
  }
}
