import Foundation
import Observation

/// 열려는 프로필 하나(`sheet(item:)`이 같은 핸들을 같은 시트로 보도록 핸들이 곧 `id`다)
struct ProfileTarget: Identifiable, Equatable {
  let handle: String

  var id: String { handle }
}

/// 앱 전체의 이동 상태: 고른 탭, 루트에 하나씩 있는 시트, 아직 받는 화면이 없는 딥 링크
@Observable
final class AppRouter {
  #if DEBUG
    var selectedTab: AppTab =
      switch DebugFixtures.value("TAB") {
      case "cards": .cards
      case "discover": .discover
      default: .home
      }
  #else
    var selectedTab: AppTab = .home
  #endif

  /// 로그인 시트. 아래 화면은 환경 값 `openLogin`으로 연다
  var isLoginSheetPresented = false
  /// 로그아웃 상태에서 로그인이 필요한 일(탭 · 담기 등)을 눌러 로그인 시트를 올렸을 때, 로그인한 채 시트가 닫히면 이어 할 동작
  @ObservationIgnored var afterLogin: (@MainActor @Sendable () -> Void)?
  /// 프로필 만들기 시트. 아래 화면은 환경 값 `openCreateProfile`로 연다
  var isCreateProfileSheetPresented = false

  /// 다른 사람 프로필 시트(교환 전). 아래 화면은 `openProfile(handle:)`로 연다
  var presentedProfile: ProfileTarget?

  /// QR 교환을 열 때마다 올린다. 명함 탭이 이 값이 바뀐 것을 보고 탭의 첫 화면 · 내 QR로 돌아간다
  var qrExchangeRequest = 0

  /// 받는 화면이 없는 `dearby://` 주소. 그 경로를 처리하는 화면이 읽고 `nil`로 비운다
  /// (처음 고른 탭만 본문을 만들 수 있으니 경로가 탭을 정해야 하면 화면이 아니라 여기 `open`에서 탭을 고른다. 연달아 오면 마지막 것만 남는다)
  var pendingLink: DeepLink?

  /// 그 핸들의 프로필(교환 전, 공개 항목만)을 시트로 연다. 핸들은 `@` 없이, 대소문자는 가리지 않는다.
  /// 로그인 시트나 프로필 만들기 시트가 떠 있는 동안에는 겹쳐 뜨지 않으니 부르는 쪽이 피한다.
  /// 참여자 목록처럼 한 탭 안에서 들어가는 화면은 `PublicProfileView(handle:)`를 `NavigationStack`에 push한다
  func openProfile(handle: String) {
    presentedProfile = ProfileTarget(handle: handle.lowercased())
  }

  /// `onOpenURL`이 넘겨 준 주소를 처리한다
  func open(_ url: URL) {
    switch DeepLink(url: url) {
    case .tab(let tab): selectedTab = tab
    case .unrecognized(let url): pendingLink = .unrecognized(url)
    case nil: break
    }
  }
}
