import SwiftUI

/// 프로그램의 정사각 썸네일(서버 program.md "썸네일과 커버"): 프로그램 로고 → 조직의 보여 줄 로고 → 브랜드 색 바탕에 조직 첫 글자.
/// 바탕색은 프로그램 색 → 조직 색 → 청록이다. 로고는 흰 상자(다크는 `LogoTile`)에 담아 어두운 바탕에서도 떠 보이게 한다.
/// 그리는 방법은 `DearbyLogoTile`
struct ProgramThumbnail: View {
  let program: Program
  var size: CGFloat = 64

  var body: some View {
    DearbyLogoTile(
      logoURL: URL.web(program.logo?.url) ?? URL.web(program.organization?.logoUrl)
        ?? URL.web(program.host?.logoUrl),
      tint: HexColor(program.brandColor) ?? HexColor(program.organization?.brandColor)
        ?? HexColor(program.host?.brandColor),
      initial: program.organization?.initial ?? program.host?.initial
        ?? String((program.hostName ?? program.name).prefix(1)),
      size: size)
  }
}
