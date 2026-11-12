import SwiftUI

extension View {
  /// 화면 · 시트 제목을 툴바 줄 왼쪽에 둔다(모든 화면이 같은 높이 · 같은 왼쪽 자리).
  /// 시스템 큰 제목처럼 위 공간을 따로 쓰지 않고, 스크롤해도 제자리에 있다.
  /// `navigationTitle`은 뒤로 가기 이름 · VoiceOver를 위해 남기고 가운데 제목은 비운다
  func dearbyLeadingTitle(_ title: String) -> some View {
    navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .topBarLeading) {
          Text(title)
            .font(.dearby(.title))
            // 툴바에 이 제목만 있으면 폭을 덜 받아 "…"로 줄어든다
            .fixedSize()
            .accessibilityAddTraits(.isHeader)
        }
        .sharedBackgroundVisibility(.hidden)
        ToolbarItem(placement: .principal) { Text("").accessibilityHidden(true) }
      }
  }
}
