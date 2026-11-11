import SwiftUI

extension View {
  /// 화면 · 시트 제목을 왼쪽 위 큰 제목으로 고정한다(시스템 `.large`).
  /// 스크롤하면 시스템이 가운데 작은 제목으로 줄이는 것은 iOS 기본 동작이라 그대로 둔다
  func dearbyLeadingTitle(_ title: String) -> some View {
    navigationTitle(title).navigationBarTitleDisplayMode(.large)
  }
}
