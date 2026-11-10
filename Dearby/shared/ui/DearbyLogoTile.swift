import SwiftUI

/// 로고 또는 첫 글자가 든 정사각 썸네일(프로그램 · 조직 공통): 로고는 흰 상자(다크는 `LogoTile`)에 담아 어두운 바탕에서도 떠 보이게 하고,
/// 로고가 없거나 받는 동안과 받지 못했을 때는 `tint`(없으면 청록) 바탕에 첫 글자를 그린다. 누를 수 없고 화면 읽기에서는 숨긴다
struct DearbyLogoTile: View {
  let logoURL: URL?
  let tint: HexColor?
  let initial: String
  var size: CGFloat = 64

  var body: some View {
    AsyncImage(url: logoURL) { phase in
      if let image = phase.image {
        image
          .resizable()
          .scaledToFit()
          .padding(size * 0.12)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(Color(.logoTile))
      } else {
        initialTile
      }
    }
    .frame(width: size, height: size)
    .clipShape(.rect(cornerRadius: size * 0.19, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: size * 0.19, style: .continuous)
        .strokeBorder(Color(.cardBorder), lineWidth: 0.5)
    }
    .accessibilityHidden(true)
  }

  private var initialTile: some View {
    Text(initial)
      .font(.dearby(size >= 56 ? .section : .headline))
      .foregroundStyle(tint?.isLight == true ? Color.black.opacity(0.85) : Color.white)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(tint?.color ?? Color(.tealFill))
  }
}
