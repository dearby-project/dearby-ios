import SwiftUI

/// 홈 탭의 루트. 화면은 뒤 이슈가 채운다.
struct HomeView: View {
  var body: some View {
    NavigationStack {
      ScrollView {}
        .background(Color(.screenBackground))
        .navigationTitle("홈")
        .navigationBarTitleDisplayMode(.inline)
    }
  }
}

#Preview {
  HomeView()
}
