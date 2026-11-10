import SwiftUI

/// 화면 모드(시안 ㉗-f): 시스템 · 라이트 · 다크, 기본은 시스템. 이 기기에만 `UserDefaults`로 둔다(토큰이 아니다).
/// 화면은 `@AppStorage(ThemeMode.storageKey)`로 읽고 쓰고, 루트가 `preferredColorScheme`으로 적용한다
enum ThemeMode: String, CaseIterable, Identifiable {
  case system
  case light
  case dark

  static let storageKey = "dearby-theme-mode"

  var id: Self { self }

  var label: String {
    switch self {
    case .system: "시스템"
    case .light: "라이트"
    case .dark: "다크"
    }
  }

  /// nil이면 시스템을 따른다
  var colorScheme: ColorScheme? {
    switch self {
    case .system: nil
    case .light: .light
    case .dark: .dark
    }
  }
}
