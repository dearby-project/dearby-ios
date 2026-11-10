import SwiftUI

/// 내 프로필 탭의 루트. 화면은 뒤 이슈가 채운다.
struct MyProfileView: View {
  var body: some View {
    NavigationStack {
      ScrollView {}
        .background(Color(.screenBackground))
        .navigationTitle("내 프로필")
        .navigationBarTitleDisplayMode(.inline)
    }
  }
}

#Preview {
  MyProfileView()
}
