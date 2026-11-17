import SwiftUI

extension View {
  /// 카드의 면(2026-11-17 결정 "라이트 바탕은 흰색, 카드는 테두리 없는 옅은 면"): 정보를 담는 면이다. 라이트는 `Card`(`#F4F6F6`)에 테두리 없음,
  /// 다크는 한 단계 밝은 `Card`에 가는 테두리(`CardBorder`)이고 그림자는 없다. 라이트 · 다크 차이는 색 asset(Any · Dark)이 가져서 여기서 모드를 나누지 않는다.
  /// 누르는 면(보조 버튼 · 타일 · 칸)은 `dearbyControlSurface`를 쓴다
  func dearbyCardSurface(cornerRadius: CGFloat = DearbyRadius.card, fill: Color = Color(.card))
    -> some View
  {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    return
      self
      .background(fill, in: shape)
      .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 1) }
  }

  /// 조작 면(웹 토큰 `control`): 누르는 면(보조 버튼 · 행동 줄의 칸 · 아이콘 버튼)이다. 라이트는 카드와 같은 옅은 면 `#F4F6F6`, 다크는 카드보다 한 단계 더 밝은 `#1F2325`이고
  /// 테두리는 카드와 같다(라이트 없음 · 다크 가는 선, 그림자 없음). 켜진 칸은 `fill`을 민트 `MintSolid`로 준다
  func dearbyControlSurface(
    cornerRadius: CGFloat = DearbyRadius.control, fill: Color = Color(.control)
  ) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    return
      self
      .background(fill, in: shape)
      .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 1) }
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
