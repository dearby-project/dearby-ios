import SwiftUI

/// 비어 있는 묶음의 표시: 아이콘(위)과 글(아래)을 가운데에 둔다(설명 줄 없음)
struct DearbyEmptyLine: View {
  let text: String
  let systemImage: String

  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: systemImage)
        .font(.system(size: 36))
        .foregroundStyle(Color(.textSecondary))
        .accessibilityHidden(true)
      Text(text)
        .font(.dearby(.body))
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)
    }
    .padding(.vertical, 16)
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
  }
}
