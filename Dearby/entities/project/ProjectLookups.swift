import Foundation

/// 저장하지 않는 조회들: 관련 앱 링크 미리 보기, GitHub 저장소 목록 · 가져오기, 기여 수 세기, GitHub 연결.
/// 화면은 `APIClient`를 직접 부르지 않고 세션을 거친다
enum ProjectLookups {
  /// `GET /v1/related-apps/preview?url=`
  static func preview(of url: String, using session: SessionStore) async throws
    -> RelatedAppPreview
  {
    try await session.send(
      APIRequest(
        method: .get, path: "/v1/related-apps/preview",
        query: [URLQueryItem(name: "url", value: url)]
      ))
  }

  /// `GET /v1/social-links/github/repositories?page=`: 연결한 GitHub 계정의 공개 저장소(최근 push 순, 쪽마다 100개)
  static func publicRepositories(page: Int, using session: SessionStore) async throws
    -> GitHubRepositoryPage
  {
    try await session.send(
      APIRequest(
        method: .get, path: "/v1/social-links/github/repositories",
        query: [URLQueryItem(name: "page", value: String(page))]))
  }

  /// `POST /v1/social-links/github/repositories`: Dearby GitHub App에 내어 준 저장소(비공개 · 조직 포함). code는 한 번만 쓸 수 있다
  static func grantedRepositories(
    code: String, codeVerifier: String?, redirectURI: String, using session: SessionStore
  ) async throws -> GitHubRepositoryPage {
    try await session.send(
      APIRequest(
        method: .post, path: "/v1/social-links/github/repositories",
        body: GitHubAuthorizationBody(
          code: code, codeVerifier: codeVerifier, redirectUri: redirectURI)))
  }

  /// `POST /v1/social-links/github/contributions`: 1개부터 10개까지, 보낸 순서로 온다. 서버가 센 숫자를 7일 기록했다가 저장할 때 붙인다
  static func contributions(of fullNames: [String], using session: SessionStore) async throws
    -> [ContributionCount]
  {
    let list: ContributionCountList = try await session.send(
      APIRequest(
        method: .post, path: "/v1/social-links/github/contributions",
        body: ContributionsBody(fullNames: fullNames)))
    return list.items
  }
}

nonisolated struct GitHubAuthorizationBody: Encodable, Sendable {
  let code: String
  /// 없으면 키를 보내지 않는다(설치 화면에서 바로 돌아온 code용. 이 앱은 늘 보낸다)
  let codeVerifier: String?
  let redirectUri: String
}

private nonisolated struct ContributionsBody: Encodable, Sendable {
  let fullNames: [String]
}
