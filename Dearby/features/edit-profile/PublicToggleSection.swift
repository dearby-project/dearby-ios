import SwiftUI

/// 공개 여부 한 줄과 안내(시안에는 없고 웹 시트의 "공개" 줄을 iOS 스위치로 옮겼다).
/// 새로 넣은 항목은 꺼진 채 시작한다. 안내는 CTA가 있는 시트라 둔다
struct PublicToggleSection: View {
  @Binding var isPublic: Bool
  var note: String?

  var body: some View {
    Section {
      Toggle("공개", isOn: $isPublic)
    } footer: {
      VStack(alignment: .leading, spacing: 4) {
        Text("끄면 명함을 주지 않은 사람에게는 보이지 않아요")
        if let note { Text(note) }
      }
    }
  }
}
