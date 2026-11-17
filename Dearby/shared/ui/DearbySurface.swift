import SwiftUI

extension View {
  /// 카드의 면(2026-11-17 결정 "그림자 · 유리 없이 평평한 면 + 얇은 테두리"): 정보를 담는 면이다. `Card` 면에 1pt 구분선(`Divider`) 테두리이고 그림자는 없다.
  /// 라이트 · 다크 차이는 `Card` · `Divider` 색 asset(Any · Dark)이 가져서 여기서 모드를 나누지 않는다.
  /// 누르는 면(보조 버튼 · 타일 · 칸)은 `dearbyControlSurface`를 쓴다
  func dearbyCardSurface(cornerRadius: CGFloat = DearbyRadius.card, fill: Color = Color(.card))
    -> some View
  {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    return
      self
      .background(fill, in: shape)
      .overlay { shape.strokeBorder(Color(.divider), lineWidth: 1) }
  }

  /// 조작 면(웹 토큰 `control`): 누르는 면(보조 버튼 · 행동 줄의 칸 · 아이콘 버튼)이다. 다크는 카드보다 한 단계 더 밝은 `#1F2325`이고
  /// 라이트 · 다크 모두 1pt 구분선 테두리로 윤곽을 낸다(그림자 없음). 켜진 칸은 `fill`을 민트 `MintSolid`로 준다
  func dearbyControlSurface(
    cornerRadius: CGFloat = DearbyRadius.control, fill: Color = Color(.control)
  ) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    return
      self
      .background(fill, in: shape)
      .overlay { shape.strokeBorder(Color(.divider), lineWidth: 1) }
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
