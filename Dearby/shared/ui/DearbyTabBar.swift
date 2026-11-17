import SwiftUI

/// 평평한 탭 막대(2026-11-17 결정 "시스템 유리 대신 Dearby 면"): 시스템 탭 막대는 떠 있는 유리 모양을 바꿀 수 없어 숨기고(`RootView`),
/// 이 막대를 탭 루트 화면의 아래 `safeAreaInset`으로 둔다. 안쪽 화면을 push하면 루트가 가려지며 막대도 함께 가려지니 따로 숨기지 않는다.
/// 카드 면 + 위쪽 1pt 구분선이고, 고른 탭은 `AccentColor` 청록, 나머지는 보조색이다. 글은 10/600
struct DearbyTabBar: View {
  struct Item: Identifiable {
    let id: Int
    let title: String
    let systemImage: String
    let selectedSystemImage: String
    let isSelected: Bool
    let action: () -> Void
  }

  let items: [Item]

  var body: some View {
    HStack(spacing: 0) {
      ForEach(items) { item in
        Button(action: item.action) {
          VStack(spacing: 3) {
            Image(systemName: item.isSelected ? item.selectedSystemImage : item.systemImage)
              .font(.system(size: 22))
              .frame(height: 26)
            Text(item.title)
              .font(.custom("Pretendard-SemiBold", size: 10, relativeTo: .caption2))
              .lineLimit(1)
              .minimumScaleFactor(0.7)
          }
          .foregroundStyle(item.isSelected ? Color.accentColor : Color(.textSecondary))
          .frame(maxWidth: .infinity, minHeight: 49)
          .contentShape(.rect)
        }
        .buttonStyle(.dearbyPress(cornerRadius: 0))
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(item.isSelected ? .isSelected : [])
        .accessibilityHint(item.isSelected ? "맨 위로 올라가요" : "")
      }
    }
    // 화면 읽기: 탭 막대로 읽힌다(`탭 막대, 홈, 선택됨, 1/5` 꼴). 큰 글씨에서는 막대가 화면을 먹지 않게 글씨를 키우는 데 한도를 둔다
    .accessibilityElement(children: .contain)
    .accessibilityAddTraits(.isTabBar)
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    .padding(.top, 2)
    .background(Color(.elevated).ignoresSafeArea(edges: .bottom))
    .overlay(alignment: .top) { Rectangle().fill(Color(.divider)).frame(height: 1) }
  }
}

private struct DearbyTabBarKey: EnvironmentKey {
  static let defaultValue: AnyView? = nil
}

extension EnvironmentValues {
  /// 루트가 정하는 탭 막대. 비어 있으면 막대를 그리지 않는다(미리보기 · 가짜 화면)
  var dearbyTabBar: AnyView? {
    get { self[DearbyTabBarKey.self] }
    set { self[DearbyTabBarKey.self] = newValue }
  }
}

extension View {
  /// 탭 루트 화면(`NavigationStack`의 첫 화면)의 아래에 탭 막대를 붙인다
  func dearbyTabBarInset() -> some View {
    modifier(DearbyTabBarInset())
  }
}

private struct DearbyTabBarInset: ViewModifier {
  @Environment(\.dearbyTabBar) private var bar

  func body(content: Content) -> some View {
    if let bar {
      // 시스템 탭 막대는 탭 루트 화면에서 숨겨야 한다(`TabView`에 붙인 것으로는 숨겨지지 않는다)
      content
        .toolbarVisibility(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { bar }
    } else {
      content
    }
  }
}
