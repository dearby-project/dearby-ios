import SwiftUI

/// 구역 소제목(시안 `dh`): 17/600 제목과 13 보조 글이 한 줄(밑줄 맞춤). 오늘 · 지원 중 · 참가 중이 쓴다
struct HomeSectionHeader: View {
  let title: String
  var sub: String?

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(title)
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityAddTraits(.isHeader)
      if let sub {
        Text(sub)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
  }
}
