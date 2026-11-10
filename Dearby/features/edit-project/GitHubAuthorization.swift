import Foundation

/// GitHub 인가 요청(서버 profile.md "GitHub 연결" 흐름 2번): PKCE, scope 없음. 연결(OAuth 앱)과 저장소 가져오기(GitHub App)는
/// 주소 · 리디렉션이 같고 `client_id`만 다르다. 리디렉션 `dearby://social-links/github`는 서버 문서의 앱 예시값이라
/// GitHub 앱 설정의 콜백 주소와 서버 `GITHUB_REDIRECT_URIS` · `GITHUB_APP_REDIRECT_URIS`에 글자 그대로 같아야 한다
nonisolated enum GitHubAuthorization {
  static let redirectPath = "//social-links/github"

  /// GitHub 연결. 로그인돼 있어도 연결할 계정을 고르게 한다(`prompt=select_account`)
  static func connect(clientID: String) -> OAuthAuthorization {
    make(clientID: clientID, extraQuery: [URLQueryItem(name: "prompt", value: "select_account")])
  }

  /// 저장소 가져오기. 이미 인가한 사용자는 화면 없이 바로 돌아오고, 연결한 계정과 다른 계정을 고르면 서버가 409로 거절하므로 계정 고르기를 넣지 않는다
  static func grant(clientID: String) -> OAuthAuthorization {
    make(clientID: clientID, extraQuery: [])
  }

  private static func make(clientID: String, extraQuery: [URLQueryItem]) -> OAuthAuthorization {
    OAuthAuthorization(
      endpoint: URL(string: "https://github.com/login/oauth/authorize")!,
      issuers: ["https://github.com"], clientID: clientID, callbackScheme: "dearby",
      redirectPath: redirectPath, extraQuery: extraQuery)
  }

  /// GitHub App 설치 화면. 설치를 마친 뒤 어디로 돌아오는지는 GitHub App 설정의 첫 콜백 주소가 정한다
  static func installURL(appName: String) -> URL? {
    URL(string: "https://github.com/apps/\(appName)/installations/new")
  }
}
