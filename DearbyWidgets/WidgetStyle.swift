import SwiftUI

/// 위젯 확장의 글자 계층. 앱의 `DearbyFont`와 같은 Pretendard 값이다(확장은 앱 모듈을 쓸 수 없어 쓰는 계층만 옮겼다).
/// 글꼴 파일은 앱의 것을 확장에도 넣고(`Dearby/shared/assets/fonts`, 프로젝트의 동기화 폴더 예외) 확장 Info.plist의 `UIAppFonts`로 등록한다
enum WidgetFont {
  /// 활동 이름(headline 17/600)
  case headline
  /// 항목 제목(innerTitle 15/600)
  case innerTitle
  /// 보조 줄(caption 13/400)
  case caption
  /// 라벨(controlLabel 13/600)
  case controlLabel
  /// 배지(badge 12/700)
  case badge
  /// 남은 시간(section 22/700)
  case countdown

  var font: Font {
    switch self {
    case .headline: .custom("Pretendard-SemiBold", size: 17, relativeTo: .headline)
    case .innerTitle: .custom("Pretendard-SemiBold", size: 15, relativeTo: .subheadline)
    case .caption: .custom("Pretendard-Regular", size: 13, relativeTo: .footnote)
    case .controlLabel: .custom("Pretendard-SemiBold", size: 13, relativeTo: .footnote)
    case .badge: .custom("Pretendard-Bold", size: 12, relativeTo: .caption)
    case .countdown: .custom("Pretendard-Bold", size: 22, relativeTo: .title2)
    }
  }
}

extension View {
  func widgetText(_ style: WidgetFont) -> some View {
    font(style.font)
  }
}

/// 활동 이름 첫 글자 원(청록 채움 + 흰 글자). 좁은 다이나믹 아일랜드 · 넓은 아일랜드 · 잠금 화면 머리에 쓴다
struct ActivityInitialMark: View {
  let initial: String
  var size: CGFloat = 24

  var body: some View {
    Text(initial)
      .font(.custom("Pretendard-Bold", size: size * 0.5))
      .foregroundStyle(.white)
      .frame(width: size, height: size)
      .background(Color(.tealFill), in: .circle)
      .accessibilityHidden(true)
  }
}

/// 시점 배지: 진행 중 `LIVE`(청록 채움), 시작 전 · 끝남(선 배지). 앱의 `DearbyBadge`와 같은 모양(높이 24 캡슐, 12/700)
struct PhaseBadge: View {
  let phase: TodayActivityPhase

  var body: some View {
    switch phase {
    case .live:
      HStack(spacing: 4) {
        Circle().fill(.white).frame(width: 6, height: 6)
        Text("LIVE")
      }
      .widgetText(.badge)
      .foregroundStyle(.white)
      .padding(.horizontal, 9)
      .frame(height: 24)
      .background(Color(.tealFill), in: .capsule)
    case .before, .ended:
      Text(phase == .before ? "시작 전" : "끝났어요")
        .widgetText(.badge)
        .foregroundStyle(Color(.textSecondary))
        .padding(.horizontal, 9)
        .frame(height: 24)
        .overlay(Capsule().strokeBorder(Color(.divider), lineWidth: 1))
    }
  }
}
