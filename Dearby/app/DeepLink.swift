import Foundation

/// 앱이 받는 `dearby://` 주소. 경로가 늘면 `unrecognized`에서 case로 올려 나눈다.
enum DeepLink: Equatable {
  /// 그 탭을 고른다(안쪽 화면에 있던 탭의 루트로 되돌리는 것은 탭별 NavigationPath가 생길 때 정한다): `dearby://home` · `dearby://discover` · `dearby://cards` · `dearby://profile`
  case tab(AppTab)
  /// 아직 받는 화면이 없는 경로(`dearby://cards/{id}`, `dearby://activities/{id}/timetable?tab=mine` 등)
  case unrecognized(URL)

  /// `dearby` 스킴이 아니면 nil
  init?(url: URL) {
    guard url.scheme?.lowercased() == "dearby" else { return nil }
    // GitHub 인가 콜백(`social-links/github?code=…`)은 인증 브라우저 세션이 직접 받는다. 1회용 code를 담은 주소가 라우터에 남지 않게 버린다
    if url.host()?.lowercased() == "social-links" { return nil }
    let isRoot = url.path().isEmpty || url.path() == "/"
    if isRoot, url.query() == nil, let tab = Self.tabs[url.host()?.lowercased() ?? ""] {
      self = .tab(tab)
    } else {
      self = .unrecognized(url)
    }
  }

  private static let tabs: [String: AppTab] = [
    "home": .home,
    "discover": .discover,
    "cards": .cards,
    "profile": .profile,
  ]
}
