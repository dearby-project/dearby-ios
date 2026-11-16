import SwiftUI

/// 설정 줄 한 칸(웹 ListRow): 청록 아이콘 · 제목(17) · 오른쪽 값(15 보조색), 묶음(`DearbyGroup`) 안의 한 줄이다.
/// 누르는 동작은 부르는 `Button` · `NavigationLink`가 맡는다. 눌러서 더 들어가면 꺾쇠(`showsChevron`),
/// 바깥(다른 앱 · 웹)으로 나가면 화살표(`isExternal`)를 오른쪽 끝에 둔다
struct SettingsRow: View {
  let title: String
  var systemImage: String?
  var value: String?
  var showsChevron = false
  var isExternal = false

  var body: some View {
    DearbyGroupRow {
      HStack(spacing: 12) {
        if let systemImage {
          Image(systemName: systemImage)
            .foregroundStyle(Color.accentColor)
            .frame(width: 22)
            .accessibilityHidden(true)
        }
        Text(title)
          .dearbyText(.bodyLarge)
          .foregroundStyle(Color(.textPrimary))
      }
    } trailing: {
      if let value {
        Text(value)
          .dearbyText(.body)
          .foregroundStyle(Color(.textSecondary))
          .multilineTextAlignment(.trailing)
      }
      if isExternal {
        Image(systemName: "arrow.up.right")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
      } else if showsChevron {
        DearbyChevron()
      }
    }
    .accessibilityElement(children: .combine)
  }
}
