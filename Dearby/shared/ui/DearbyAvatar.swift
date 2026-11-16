import SwiftUI

/// 사진이 있으면 사진, 없으면 이름 첫 글자를 담는 원(시안 ㉗-a · ㉗-b · ㉗-h). 누를 수 없고 화면 읽기에서는 숨긴다.
/// 사진을 받는 동안과 받지 못했을 때는 이름 첫 글자가 보인다. 큰 글씨에서 이름 글자가 원을 넘지 않게 원도 함께 커진다
struct DearbyAvatar: View {
  let name: String
  var imageURL: URL?
  var style: DearbyTextStyle = .title
  @ScaledMetric private var diameter: CGFloat

  init(name: String, imageURL: URL? = nil, diameter: CGFloat = 80, style: DearbyTextStyle = .title)
  {
    self.name = name
    self.imageURL = imageURL
    self.style = style
    _diameter = ScaledMetric(wrappedValue: diameter, relativeTo: .title)
  }

  var body: some View {
    Text(name.first.map(String.init) ?? "")
      .font(.dearby(style))
      .foregroundStyle(Color(.mintForeground))
      .frame(width: diameter, height: diameter)
      .background(Color(.tealSoft), in: .circle)
      .overlay {
        AsyncImage(url: imageURL) { image in
          image.resizable().scaledToFill()
        } placeholder: {
          Color.clear
        }
      }
      .clipShape(.circle)
      .accessibilityHidden(true)
  }
}
