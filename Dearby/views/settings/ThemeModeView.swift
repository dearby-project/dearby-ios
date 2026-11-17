import SwiftUI

/// 화면 모드(시안 ㉗-f): 시스템 · 라이트 · 다크 세 칸. 고르면 바로 바뀌고 이 기기에 기억한다.
/// 시안의 미리 보기 그림 대신 시스템 선택 목록의 체크 표시를 쓴다
struct ThemeModeView: View {
  @AppStorage(ThemeMode.storageKey) private var themeMode = ThemeMode.system

  var body: some View {
    ScrollView {
      DearbyGroupSection {
        ForEach(ThemeMode.allCases) { mode in
          Button {
            themeMode = mode
          } label: {
            DearbyGroupRow {
              Text(mode.label)
                .dearbyText(.bodyLarge)
                .foregroundStyle(Color(.textPrimary))
            } trailing: {
              DearbyRadio(isSelected: themeMode == mode)
            }
          }
          .buttonStyle(.dearbyPress)
          .accessibilityAddTraits(themeMode == mode ? .isSelected : [])
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("화면 모드")
    .toolbarVisibility(.hidden, for: .tabBar)
  }
}
