import SwiftUI

extension View {
  /// 카드의 면(웹 토큰 `card` · `shadow-control`): 정보를 담는 면이다. 라이트는 흰 면에 부드러운 그림자,
  /// 다크는 바탕(`#0F1112`)보다 한 단계 밝은 `#171A1B`에 그림자 없이 바깥 0.5pt 흰색 6% 선이다.
  /// 두 모드의 차이는 `Card` · `CardShadow` · `CardBorder` 색 asset(Any · Dark)이 가져서 여기서 모드를 나누지 않는다.
  /// 누르는 면(보조 버튼 · 타일 · 칸)은 `dearbyControlSurface`를 쓴다
  func dearbyCardSurface(cornerRadius: CGFloat = DearbyRadius.card, fill: Color = Color(.card))
    -> some View
  {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    // 그림자는 면(배경 도형)에만 붙인다. 뒤에 붙이면 카드 안 글자에도 그림자가 생긴다
    return
      self
      .background {
        shape
          .fill(fill)
          .shadow(color: Color(.cardShadow), radius: 7, y: 2)
      }
      .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
  }

  /// 조작 면(웹 토큰 `control`): 누르는 흰 면(보조 버튼 · 행동 줄의 칸 · 아이콘 버튼)이다. 라이트는 카드와 같은 흰 면과 그림자,
  /// 다크는 카드보다 한 단계 더 밝은 `#1F2325`에 바깥 0.5pt 흰색 6% 선과 위쪽 안쪽 1pt 흰색 8% 선(`dearbyTopHighlight`)이라
  /// 바탕 위에서도 카드 위에서도 윤곽이 보인다. 켜진 칸은 `fill`을 민트 `MintSolid`로 준다(위쪽 밝은 선은 그대로 붙는다)
  func dearbyControlSurface(
    cornerRadius: CGFloat = DearbyRadius.control, fill: Color = Color(.control)
  ) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    return
      self
      .background {
        shape
          .fill(fill)
          .shadow(color: Color(.cardShadow), radius: 7, y: 2)
      }
      .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
      .dearbyTopHighlight(in: shape)
  }

  /// 면의 위쪽 가장자리 안쪽에 1pt 밝은 선을 얹는다(다크의 조작 면 · 채움 버튼이 빛을 받은 것처럼 보이게, 웹의 `inset 0 1px`).
  /// 선은 위에서 아래로 사라지고 모서리를 따라 돈다. 라이트에서는 `ControlHighlight`가 투명이라 보이지 않는다
  func dearbyTopHighlight(in shape: some InsettableShape) -> some View {
    overlay {
      shape
        .strokeBorder(
          LinearGradient(
            stops: [
              .init(color: Color(.controlHighlight), location: 0),
              .init(color: Color(.controlHighlight).opacity(0), location: 0.5),
            ], startPoint: .top, endPoint: .bottom),
          lineWidth: 1
        )
        .allowsHitTesting(false)
    }
  }
}

#Preview("라이트") {
  Text("카드")
    .dearbyText(.headline)
    .foregroundStyle(Color(.textPrimary))
    .padding(DearbyMetrics.screenHorizontal)
    .dearbyCardSurface()
    .padding(DearbyMetrics.screenHorizontal)
    .background(Color(.screenBackground))
}

#Preview("다크") {
  Text("카드")
    .dearbyText(.headline)
    .foregroundStyle(Color(.textPrimary))
    .padding(DearbyMetrics.screenHorizontal)
    .dearbyCardSurface()
    .padding(DearbyMetrics.screenHorizontal)
    .background(Color(.screenBackground))
    .preferredColorScheme(.dark)
}
