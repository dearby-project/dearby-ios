import SwiftUI

/// 발견 탭의 루트. 화면은 뒤 이슈가 채운다.
struct DiscoverView: View {
  var body: some View {
    NavigationStack {
      ScrollView {}
        .background(Color(.screenBackground))
        .navigationTitle("발견")
        .navigationBarTitleDisplayMode(.inline)
    }
  }
}

#Preview {
  DiscoverView()
}
