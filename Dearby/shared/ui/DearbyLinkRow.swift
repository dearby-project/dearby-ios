import SwiftUI

/// 바깥 사이트를 여는 줄(주최 묶음의 공식 안내, 프로그램 화면의 공식 사이트): 왼쪽 위 화살표 + 청록 제목 + 호스트(시안 `.link`)
struct DearbyLinkRow: View {
  let title: String
  let url: URL

  var body: some View {
    // 시안 `.link`: 청록 아이콘 + 청록 13/600 제목 + 보조색 호스트
    Link(destination: url) {
      HStack(spacing: 6) {
        Image(systemName: "arrow.up.right")
          .font(.system(size: 14, weight: .semibold))
          .accessibilityHidden(true)
        Text(title).dearbyText(.controlLabel)
        Text(url.displayHost)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
        Spacer(minLength: 0)
      }
      .foregroundStyle(Color.accentColor)
      .frame(minHeight: 44)
      .contentShape(.rect)
      .accessibilityElement(children: .combine)
    }
  }
}
