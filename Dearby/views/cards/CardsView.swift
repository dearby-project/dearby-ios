import SwiftUI

/// 명함 탭의 루트. 화면은 뒤 이슈가 채운다.
struct CardsView: View {
  var body: some View {
    NavigationStack {
      ScrollView {}
        .background(Color(.screenBackground))
        .navigationTitle("명함")
        .navigationBarTitleDisplayMode(.inline)
    }
  }
}

#Preview {
  CardsView()
}
