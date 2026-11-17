import SwiftUI

/// 직접 만든 누르는 면(카드 · 줄 · 칸)의 눌림 표현(Apple HIG: 직접 만든 단추에는 늘 눌림 상태를 넣는다): 눌린 동안 면을 한 단계 진하게 한다.
/// 라이트는 검정, 다크는 흰색을 얹는다(`Color.primary`). 시스템 `List` 줄의 기본 강조는 그대로 쓰고, 목록 밖의 카드 · 단추 모양 `Button` · `NavigationLink`에 쓴다
struct DearbyPressStyle: ButtonStyle {
  var cornerRadius: CGFloat = DearbyRadius.section

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .overlay {
        if configuration.isPressed {
          RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.primary.opacity(0.07))
            .allowsHitTesting(false)
        }
      }
  }
}

extension ButtonStyle where Self == DearbyPressStyle {
  static var dearbyPress: DearbyPressStyle { DearbyPressStyle() }

  static func dearbyPress(cornerRadius: CGFloat) -> DearbyPressStyle {
    DearbyPressStyle(cornerRadius: cornerRadius)
  }
}
