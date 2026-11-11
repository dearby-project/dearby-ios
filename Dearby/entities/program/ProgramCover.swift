import SwiftUI

/// 프로그램 커버. 커버가 없거나 받지 못하면 브랜드 색 바탕(시안 ④ "커버가 없을 때"는 프로그램 이름을 얹는다)
struct ProgramCover: View {
  let program: Program
  /// 커버가 없을 때 이름을 얹을지(활동 상세). 아니면 브랜드 색만(프로그램 화면 배너, 이름이 바로 아래 있다)
  var showsNameWithoutCover = false
  /// 정하면 커버 비율 대신 이 비율로 그린다
  var fixedRatio: CGFloat?

  var body: some View {
    Color.clear
      .aspectRatio(ratio, contentMode: .fit)
      .overlay {
        AsyncImage(url: URL.web(program.cover?.url)) { phase in
          if let image = phase.image {
            image.resizable().scaledToFill()
          } else {
            fallback
          }
        }
      }
      .clipShape(.rect(cornerRadius: DearbyRadius.card, style: .continuous))
      .accessibilityHidden(true)
  }

  /// 커버 비율을 따르되 너무 길거나 납작하지 않게
  private var ratio: CGFloat {
    if let fixedRatio { return fixedRatio }
    guard let width = program.cover?.width, let height = program.cover?.height, height > 0 else {
      return 16.0 / 9.0
    }
    return min(max(CGFloat(width) / CGFloat(height), 1.3), 2.0)
  }

  private var fallback: some View {
    let tint =
      HexColor(program.brandColor) ?? HexColor(program.organization?.brandColor)
      ?? HexColor(program.host?.brandColor)
    return Text(showsNameWithoutCover ? program.name : "")
      .font(.dearby(.title))
      .foregroundStyle(tint?.isLight == true ? Color.black.opacity(0.85) : Color.white)
      .multilineTextAlignment(.center)
      .padding(16)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(tint?.color ?? Color(.tealFill))
  }
}
