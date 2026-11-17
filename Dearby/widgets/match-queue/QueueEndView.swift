import SwiftUI

/// 맞춤 대기열을 다 봤을 때(시안 ㉒-b): 그림 + 제목 + 보조 문구 한 묶음이 가운데에 온다.
/// 더 받아도 그대로였거나 오늘 고른 활동이 없으면 제목이 "오늘 더 고를 활동이 없어요"다
struct QueueEndView: View {
  let title: String

  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: "checkmark.seal.fill")
        .font(.system(size: 112))
        .foregroundStyle(Color(.tealFill))
        .padding(.bottom, 16)
        .accessibilityHidden(true)
      Text(title)
        .dearbyText(.section)
        .foregroundStyle(Color(.textPrimary))
      Text("내일 새 활동을 골라 드려요")
        .dearbyText(.body)
        .foregroundStyle(Color(.textSecondary))
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .combine)
  }
}
