import Foundation
import Observation

/// 앱 전체의 이동 상태: 고른 탭과, 아직 받는 화면이 없는 딥 링크
@Observable
final class AppRouter {
  var selectedTab: AppTab = .home

  /// 받는 화면이 없는 `dearby://` 주소. 그 경로를 처리하는 화면이 읽고 `nil`로 비운다
  var pendingLink: DeepLink?

  /// `onOpenURL`이 넘겨 준 주소를 처리한다
  func open(_ url: URL) {
    switch DeepLink(url: url) {
    case .tab(let tab): selectedTab = tab
    case .unrecognized(let url): pendingLink = .unrecognized(url)
    case nil: break
    }
  }
}
