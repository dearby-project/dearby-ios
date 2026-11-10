import SwiftUI

/// 글자 계층 열 가지(시안 "글자 계층", 모두 Pretendard). 같은 역할은 늘 같은 계층이고 새 크기를 만들지 않는다.
/// 탭 막대 라벨과 상태 표시줄은 시스템 기본이라 여기에 없다.
/// 글자 크기는 `relativeTo`로 Dynamic Type에 따라 함께 커진다.
enum DearbyTextStyle {
  /// 화면 제목 26/700: 상세·프로그램·조직 이름
  case title
  /// 섹션 제목 22/700: 홈 묶음 제목, 내 활동 월
  case section
  /// 소제목·행 제목 17/600: 날짜 머리글, 활동명·프로그램명, 고정 CTA
  case headline
  /// 행 안 제목 15/600: 카드 섹션 이름, 일정 행 제목, 타임라인 제목
  case innerTitle
  /// 본문 15/400: 소개, 경로, 메뉴 항목, 자격
  case body
  /// 보조 13/400: 조직 줄, 메타 줄, 날짜·시각, 안내
  case caption
  /// 컨트롤 라벨 13/600: 버튼·칩·링크
  case controlLabel
  /// 배지 12/700: D-day, 상태, 상태 글리프 줄
  case badge
  /// 마이크로 11/400: 트랙 이름
  case micro
  /// 마이크로 11/700: 현재 단계·진행 일수·알림 수
  case microBold

  fileprivate var fontName: String {
    switch self {
    case .title, .section, .badge, .microBold: "Pretendard-Bold"
    case .headline, .innerTitle, .controlLabel: "Pretendard-SemiBold"
    case .body, .caption, .micro: "Pretendard-Regular"
    }
  }

  fileprivate var size: CGFloat {
    switch self {
    case .title: 26
    case .section: 22
    case .headline: 17
    case .innerTitle, .body: 15
    case .caption, .controlLabel: 13
    case .badge: 12
    case .micro, .microBold: 11
    }
  }

  /// Dynamic Type 배율을 따라갈 기준 시스템 스타일
  fileprivate var relativeTo: Font.TextStyle {
    switch self {
    case .title: .title
    case .section: .title2
    case .headline: .headline
    case .innerTitle, .body: .subheadline
    case .caption, .controlLabel: .footnote
    case .badge: .caption
    case .micro, .microBold: .caption2
    }
  }
}

extension Font {
  /// `Text("활동명").font(.dearby(.headline))`처럼 쓴다
  static func dearby(_ style: DearbyTextStyle) -> Font {
    .custom(style.fontName, size: style.size, relativeTo: style.relativeTo)
  }
}
