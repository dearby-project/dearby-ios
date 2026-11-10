import Foundation

/// GitHub 인가 결과를 서버에 보내는 본문(연결 `POST /v1/social-links/github`과 저장소 가져오기 `POST …/repositories`가 함께 쓴다)
nonisolated struct GitHubAuthorizationBody: Encodable, Sendable {
  let code: String
  /// 없으면 키를 보내지 않는다(설치 화면에서 바로 돌아온 code용. 이 앱은 늘 보낸다)
  let codeVerifier: String?
  let redirectUri: String
}
