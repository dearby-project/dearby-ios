import SwiftUI

/// 설정 줄 한 칸(시안 `.prow`): 청록 아이콘 · 제목 · 오른쪽 값. 누르는 동작과 꺾쇠는 부르는 `Button` · `NavigationLink`가 맡는다
struct SettingsRow: View {
  let title: String
  var systemImage: String?
  var value: String?
  /// 바깥(다른 앱 · 웹)으로 나가는 줄이면 오른쪽에 화살표를 둔다
  var isExternal = false

  var body: some View {
    HStack(spacing: 12) {
      if let systemImage {
        Image(systemName: systemImage)
          .foregroundStyle(Color.accentColor)
          .frame(width: 22)
          .accessibilityHidden(true)
      }
      Text(title)
        .foregroundStyle(Color(.textPrimary))
      Spacer(minLength: 8)
      if let value {
        Text(value)
          .foregroundStyle(Color(.textSecondary))
          .multilineTextAlignment(.trailing)
      }
      if isExternal {
        Image(systemName: "arrow.up.right")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
      }
    }
    .contentShape(.rect)
  }
}
