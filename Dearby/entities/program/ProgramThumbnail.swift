import SwiftUI

/// 프로그램의 정사각 썸네일(서버 program.md "썸네일과 커버"): 프로그램 로고 → 조직의 보여 줄 로고 → 브랜드 색 바탕에 조직 첫 글자.
/// 바탕색은 프로그램 색 → 조직 색 → 청록이다. 로고는 흰 상자(다크는 `LogoTile`)에 담아 어두운 바탕에서도 떠 보이게 한다.
/// 받는 동안과 받지 못했을 때는 첫 글자 모양이다. 누를 수 없고 화면 읽기에서는 숨긴다
struct ProgramThumbnail: View {
  let program: Program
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

  private var logoURL: URL? {
    URL.web(program.logo?.url) ?? URL.web(program.organization.logoUrl)
  }

  private var tint: HexColor? {
    HexColor(program.brandColor) ?? HexColor(program.organization.brandColor)
  }

  private var initialTile: some View {
    Text(program.organization.initial ?? String(program.organization.name.prefix(1)))
      .font(.dearby(size >= 56 ? .section : .headline))
      .foregroundStyle(tint?.isLight == true ? Color.black.opacity(0.85) : Color.white)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(tint?.color ?? Color(.tealFill))
  }
}
