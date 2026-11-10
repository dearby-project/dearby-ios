import SwiftUI

/// 바깥 사이트를 여는 줄(주최 묶음의 공식 안내, 프로그램 화면의 공식 사이트): 제목 + 호스트 + 오른쪽 위 화살표
struct DearbyLinkRow: View {
  let title: String
  let url: URL

  var body: some View {
    Link(destination: url) {
      HStack {
        Text(title).font(.dearby(.controlLabel))
        Text(url.displayHost)
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
        Spacer(minLength: 0)
        Image(systemName: "arrow.up.right")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
      }
      .contentShape(.rect)
      .accessibilityElement(children: .combine)
    }
    .foregroundStyle(Color(.textPrimary))
  }
}
