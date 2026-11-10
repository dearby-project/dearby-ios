import Foundation
import Observation

/// 앱 전체의 이동 상태: 고른 탭, 루트에 하나씩 있는 시트, 아직 받는 화면이 없는 딥 링크
@Observable
final class AppRouter {
  var selectedTab: AppTab = .home

  /// 로그인 시트. 아래 화면은 환경 값 `openLogin`으로 연다
  var isLoginSheetPresented = false
  /// 프로필 만들기 시트. 아래 화면은 환경 값 `openCreateProfile`로 연다
  var isCreateProfileSheetPresented = false

  /// 받는 화면이 없는 `dearby://` 주소. 그 경로를 처리하는 화면이 읽고 `nil`로 비운다
  /// (처음 고른 탭만 본문을 만들 수 있으니 경로가 탭을 정해야 하면 화면이 아니라 여기 `open`에서 탭을 고른다. 연달아 오면 마지막 것만 남는다)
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
