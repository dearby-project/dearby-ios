import SwiftUI

/// 사진 대신 이름 첫 글자를 담는 원(시안 ㉗-a · ㉗-b · ㉗-h). 누를 수 없고 화면 읽기에서는 숨긴다.
/// 큰 글씨에서 이름 글자가 원을 넘지 않게 원도 함께 커진다
struct DearbyAvatar: View {
  let name: String
  var style: DearbyTextStyle = .title
  @ScaledMetric private var diameter: CGFloat

  init(name: String, diameter: CGFloat = 80, style: DearbyTextStyle = .title) {
    self.name = name
    self.style = style
    _diameter = ScaledMetric(wrappedValue: diameter, relativeTo: .title)
  }

  var body: some View {
    Text(name.first.map(String.init) ?? "")
      .font(.dearby(style))
      .foregroundStyle(Color.accentColor)
      .frame(width: diameter, height: diameter)
      .background(Color(.tealSoft), in: .circle)
      .accessibilityHidden(true)
  }
}
