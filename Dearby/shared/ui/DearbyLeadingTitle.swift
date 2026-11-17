import SwiftUI

extension View {
  /// 화면 · 시트 제목: 시스템 내비게이션 막대의 가운데 제목(시안 `.nav h1`, 17/600)이고 막대 항목은 시스템 유리 그대로다.
  /// 이름은 처음 왼쪽 제목이었을 때의 것이고 호출 59곳을 그대로 두려고 남겼다
  func dearbyLeadingTitle(_ title: String) -> some View {
    navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
  }
}
