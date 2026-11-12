import SwiftUI

/// 맞춤 대기열 전체 화면(시안 ㉒-0 → ㉒ → ㉒-b). 흐름은 다음 PR이 채운다
struct MatchQueueView: View {
  let model: MatchQueueModel

  var body: some View {
    NavigationStack {
      Color(.screenBackground)
        .toolbar {
          ToolbarItem(placement: .topBarLeading) {
            Button("닫기", systemImage: "xmark") { model.close() }
          }
        }
    }
  }
}
