import SwiftUI

/// 대기열 카드의 바탕: 커버 이미지가 있으면 그것을, 없으면 브랜드 색 위에 흰 상자의 로고(그것도 없으면 조직 첫 글자).
/// `logoSize`는 흰 상자의 한 변이고 칸 크기는 부르는 쪽이 정한다
struct QueueCoverTile: View {
  let program: QueueProgram
  let logoSize: CGFloat

  var body: some View {
    if let cover = program.cover {
      Color.clear
        .overlay { Image(cover).resizable().scaledToFill() }
        .clipped()
        .accessibilityHidden(true)
    } else {
      brandTile
    }
  }

  private var brandTile: some View {
    ZStack {
      (HexColor(program.color)?.color ?? Color(.tealFill))
      RoundedRectangle(cornerRadius: logoSize * 0.2, style: .continuous)
        .fill(.white)
        .frame(width: logoSize, height: logoSize)
        .overlay {
          if let logo = program.logo {
            Image(logo)
              .resizable()
              .scaledToFit()
              .padding(logoSize * 0.14)
          } else {
            Text(String(program.organization.prefix(1)))
              .font(.dearby(logoSize >= 40 ? .section : .microBold))
              .foregroundStyle(Color(.tealFill))
          }
        }
        .shadow(color: .black.opacity(0.18), radius: logoSize * 0.12, y: logoSize * 0.08)
    }
    .accessibilityHidden(true)
  }
}
