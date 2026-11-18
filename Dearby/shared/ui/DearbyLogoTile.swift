import SwiftUI

/// 로고 또는 첫 글자가 든 정사각 썸네일(프로그램 · 조직 공통): 로고는 `LogoTile` 상자에 담고 가는 테두리로 경계를 낸다.
/// 상자는 라이트 · 다크 모두 흰색이다: 받는 로고 그림에 흰 바탕이 들어 있는 것이 많아, 웹처럼 다크에서 바탕색 상자를 쓰면
/// 어두운 상자 안에 흰 네모가 떠 보인다(시뮬레이터에서 확인). 어두운 로고가 다크 바탕에서 사라지지도 않는다.
/// 로고가 없거나 받는 동안과 받지 못했을 때는 `tint`(없으면 청록) 바탕에 첫 글자를 그린다. 누를 수 없고 화면 읽기에서는 숨긴다
struct DearbyLogoTile: View {
  let logoURL: URL?
  let tint: HexColor?
  let initial: String
  var size: CGFloat = 64

  /// 모서리(웹 Thumbnail): 56부터 96 미만은 12, 그보다 작으면 10, 96부터는 16
  private var cornerRadius: CGFloat {
    if size >= 96 { return DearbyRadius.section }
    return size >= 56 ? DearbyRadius.control : 10
  }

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
    .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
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

extension View {
  /// 배너에 걸친 머리 썸네일(프로그램 · 조직 화면, 76)의 둘레 3pt 테두리: 화면 바탕색으로 두른다. 썸네일이 배너와 같은 브랜드 색이면
  /// 경계가 사라져 이름 첫 글자 상자만 떠 보이던 것을 막는다(2026-11-18 점검). 바깥으로 3pt 늘어나므로 놓는 자리에서 그만큼 당긴다
  func dearbyHeadThumbnailRing(cornerRadius: CGFloat = DearbyRadius.control) -> some View {
    padding(3)
      .background(
        Color(.screenBackground),
        in: .rect(cornerRadius: cornerRadius + 3, style: .continuous))
  }
}
