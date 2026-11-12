import SwiftUI

/// 발견 탭의 루트. 화면은 뒤 이슈가 채운다.
struct DiscoverView: View {
  var body: some View {
    NavigationStack {
      ScrollView {}
        .background(Color(.screenBackground))
        .dearbyLeadingTitle("발견")
    }
  }
}

#Preview {
  DiscoverView()
}
