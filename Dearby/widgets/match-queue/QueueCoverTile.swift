import SwiftUI

/// 대기열 카드의 바탕: 프로그램 커버가 있으면 그것을, 없으면 브랜드 색 위에 흰 상자의 로고(그것도 없으면 조직 첫 글자).
/// `logoSize`는 흰 상자의 한 변이고 칸 크기는 부르는 쪽이 정한다
struct QueueCoverTile: View {
  let program: Program
  let logoSize: CGFloat
  /// 커버가 없을 때 로고 상자를 위로 올리는 만큼(아래 글 묶음과 겹치지 않게). 바탕색은 칸 전체를 채운다
  var logoBottomInset: CGFloat = 0

  private var tint: HexColor? {
    HexColor(program.brandColor) ?? HexColor(program.organization?.brandColor)
      ?? HexColor(program.host?.brandColor)
  }

  var body: some View {
    if let cover = URL.web(program.cover?.url) {
      Color.clear
        .overlay {
          AsyncImage(url: cover) { phase in
            if let image = phase.image {
              image.resizable().scaledToFill()
            } else {
              brandTile
            }
          }
        }
        .clipped()
        .accessibilityHidden(true)
    } else {
      brandTile
    }
  }

  private var initial: String {
    program.organization?.initial ?? program.host?.initial
      ?? String((program.hostName ?? program.name).prefix(1))
  }

  private var brandTile: some View {
    ZStack {
      (tint?.color ?? Color(.tealFill))
      RoundedRectangle(cornerRadius: logoSize * 0.2, style: .continuous)
        .fill(.white)
        .frame(width: logoSize, height: logoSize)
        .overlay {
          AsyncImage(
            url: URL.web(program.logo?.url) ?? URL.web(program.organization?.logoUrl)
              ?? URL.web(program.host?.logoUrl)
          ) { phase in
            if let image = phase.image {
              image.resizable().scaledToFit().padding(logoSize * 0.14)
            } else {
              Text(initial)
                .font(.dearby(logoSize >= 40 ? .section : .microBold))
                .foregroundStyle(Color(.tealFill))
            }
          }
        }
        .shadow(color: .black.opacity(0.18), radius: logoSize * 0.12, y: logoSize * 0.08)
        .padding(.bottom, logoBottomInset)
    }
    .accessibilityHidden(true)
  }
}
