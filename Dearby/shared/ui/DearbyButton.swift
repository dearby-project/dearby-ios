import SwiftUI

/// 채움이 있는 버튼의 모양(웹 디자인 시스템 Button). 화면마다 `.borderedProminent`에 색을 따로 주지 않고 이것 하나를 쓴다:
/// 청록 채움은 라이트 · 다크 모두 `TealFill`(#007F80) + 흰 글자다.
/// 면을 직접 칠해 시스템 버튼 강조를 쓸 수 없어서 눌린 동안은 면을 한 단계 진하게 한다. 꺼진 버튼은 50%.
/// 접근성 글자 크기에서는 라벨이 줄임 없이 여러 줄로 늘어난다
struct DearbyButtonStyle: ButtonStyle {
  enum Kind {
    /// 청록 채움 + 흰 글자. 라이트에서만 청록 그림자가 붙는다
    case primary
    /// 민트 채움 + 민트 위 청록 글자(`MintForeground`)
    case mint
    /// 조작 면(`Control`: 라이트 흰색, 다크 `#1F2325`) + 글자색. 라이트는 카드와 같은 그림자, 다크는 가는 테두리와 위쪽 밝은 선
    case outline
  }

  enum Size {
    /// 높이 52, 모서리 14, 17/600: 고정 CTA
    case large
    /// 높이 44, 모서리 12, 15/600
    case regular
    /// 높이 32 캡슐(모서리를 높이보다 크게 줘서 큰 글씨에서도 캡슐이다), 13/600. 누르는 자리는 위아래로 44까지 넓힌다
    case small
  }

  var kind = Kind.primary
  var size = Size.regular
  /// 놓인 자리의 폭을 채운다
  var fillsWidth = false
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.dynamicTypeSize) private var typeSize

  func makeBody(configuration: Configuration) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    configuration.label
      .dearbyText(textStyle)
      .foregroundStyle(foreground)
      // 접근성 글자 크기에서는 한 줄에 우겨 넣지 않고(`…`로 잘린다) 여러 줄로 늘어난다. 높이는 최소값이라 함께 커진다
      .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
      .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.8)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
      .padding(.horizontal, horizontalPadding)
      .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height)
      .background {
        // 그림자는 면에만 붙인다(글자에는 붙지 않게)
        shape
          .fill(fill)
          .shadow(color: shadow.color, radius: shadow.radius, y: shadow.y)
      }
      .overlay {
        if kind != .primary { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
      }
      // 다크에서 민트 · 조작 면 버튼의 위쪽에 밝은 선을 얹어 바탕과 카드 위에서 윤곽을 낸다(청록 채움은 그대로다)
      .overlay {
        if kind != .primary { Color.clear.dearbyTopHighlight(in: shape) }
      }
      .frame(minHeight: 44)
      .contentShape(.rect)
      // 눌린 동안 면을 한 단계 진하게(흐리게 하지 않는다). 꺼진 버튼은 50%
      .overlay {
        if configuration.isPressed {
          shape.fill(Color.black.opacity(0.14)).allowsHitTesting(false)
        }
      }
      .opacity(isEnabled ? 1 : 0.5)
  }

  private var textStyle: DearbyTextStyle {
    switch size {
    case .large: .headline
    case .regular: .innerTitle
    case .small: .controlLabel
    }
  }

  private var height: CGFloat {
    switch size {
    case .large: 52
    case .regular: 44
    case .small: 32
    }
  }

  private var cornerRadius: CGFloat {
    switch size {
    case .large: DearbyRadius.cta
    case .regular: DearbyRadius.control
    case .small: 100
    }
  }

  private var horizontalPadding: CGFloat {
    switch size {
    case .large: fillsWidth ? 12 : 24
    case .regular: fillsWidth ? 12 : 18
    case .small: 14
    }
  }

  private var fill: Color {
    switch kind {
    case .primary: Color(.tealFill)
    case .mint: Color(.mintSolid)
    case .outline: Color(.control)
    }
  }

  private var foreground: Color {
    switch kind {
    case .primary: .white
    case .mint: Color(.mintForeground)
    case .outline: Color(.textPrimary)
    }
  }

  private var shadow: (color: Color, radius: CGFloat, y: CGFloat) {
    switch kind {
    case .primary: (Color(.primaryShadow), 8, 4)
    case .mint, .outline: (Color(.cardShadow), 7, 2)
    }
  }
}

extension ButtonStyle where Self == DearbyButtonStyle {
  /// `Button("다시 불러오기") { … }.buttonStyle(.dearby())`처럼 쓴다
  static func dearby(
    _ kind: DearbyButtonStyle.Kind = .primary, size: DearbyButtonStyle.Size = .regular,
    fillsWidth: Bool = false
  ) -> DearbyButtonStyle {
    DearbyButtonStyle(kind: kind, size: size, fillsWidth: fillsWidth)
  }
}

#Preview {
  VStack(spacing: 16) {
    Button("신청하러 가기") {}.buttonStyle(.dearby(size: .large, fillsWidth: true))
    Button("다시 불러오기") {}.buttonStyle(.dearby())
    Button("건너뛰기") {}.buttonStyle(.dearby(.outline))
    Button("다시 시도") {}.buttonStyle(.dearby(.mint, size: .small))
    Button("꺼진 버튼") {}.buttonStyle(.dearby()).disabled(true)
  }
  .padding(DearbyMetrics.screenHorizontal)
  .background(Color(.screenBackground))
}
