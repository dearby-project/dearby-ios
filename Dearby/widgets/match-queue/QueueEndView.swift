import SwiftUI

/// 맞춤 대기열을 다 봤을 때(시안 ㉒-b): 그림 + 제목 + 보조 문구 한 묶음이 가운데에 온다
struct QueueEndView: View {
  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: "checkmark.seal.fill")
        .font(.system(size: 112))
        .foregroundStyle(Color(.tealFill))
        .padding(.bottom, 16)
        .accessibilityHidden(true)
      Text("오늘 대기열을 다 봤어요")
        .font(.dearby(.section))
        .foregroundStyle(Color(.textPrimary))
      Text("내일 새 프로그램을 골라 드려요")
        .font(.dearby(.body))
        .foregroundStyle(Color(.textSecondary))
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .accessibilityElement(children: .combine)
  }
}
