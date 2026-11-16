import SwiftUI

extension View {
  /// 카드·컨트롤의 면(웹 `shadow-control`). 면의 색 `Card`는 두 모드 모두 화면 바탕과 같고,
  /// 라이트는 부드러운 그림자, 다크는 그림자 없이 0.5pt 테두리로 경계를 낸다.
  /// 두 모드의 차이는 `CardShadow`·`CardBorder` 색 asset(Any · Dark)이 가져서 여기서 모드를 나누지 않는다.
  /// 켜진 컨트롤(민트 면)은 `fill`을 불투명한 민트 `MintSolid`로 준다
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
