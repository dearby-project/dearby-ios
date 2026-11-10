import CryptoKit
import Foundation

/// 브라우저(`ASWebAuthenticationSession`)로 여는 OAuth 인가 요청 하나(Google · 디스코드 · GitHub).
/// PKCE verifier와 state를 새로 만들고, 돌아온 주소가 이 요청의 답인지 확인해 인가 코드를 꺼낸다.
nonisolated struct OAuthAuthorization: Sendable {
  /// 서버나 토큰 교환에 함께 보내는 PKCE verifier(43자 base64url)
  let codeVerifier: String
  /// 인가 요청과 토큰 교환에 글자 그대로 같은 값을 보낸다
  let redirectURI: String
  /// `ASWebAuthenticationSession`이 가로챌 scheme(`redirectURI`의 scheme)
  let callbackScheme: String
  /// 브라우저로 열 주소
  let url: URL
  private let state: String
  private let issuers: Set<String>

  /// - Parameters:
  ///   - endpoint: 제공자의 인가 주소
  ///   - issuers: 돌아온 주소에 `iss`가 있으면 그중 하나여야 한다(RFC 9207)
  ///   - extraQuery: 제공자마다 더하는 칸(scope, nonce 등)
  init(
    endpoint: URL, issuers: Set<String>, clientID: String, callbackScheme: String,
    redirectPath: String, extraQuery: [URLQueryItem]
  ) {
    let verifier = Self.randomToken()
    codeVerifier = verifier
    state = Self.randomToken()
    self.issuers = issuers
    self.callbackScheme = callbackScheme
    redirectURI = "\(callbackScheme):\(redirectPath)"
    var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
    components.queryItems =
      [
        URLQueryItem(name: "response_type", value: "code"),
        URLQueryItem(name: "client_id", value: clientID),
        URLQueryItem(name: "redirect_uri", value: redirectURI),
        URLQueryItem(name: "state", value: state),
        URLQueryItem(
          name: "code_challenge", value: Self.base64URL(SHA256.hash(data: Data(verifier.utf8)))),
        URLQueryItem(name: "code_challenge_method", value: "S256"),
      ] + extraQuery
    url = components.url!
  }

  /// 돌아온 주소에서 인가 코드를 꺼낸다. 사용자가 거절했으면 `cancelled`, 이 요청의 답이 아니면 `invalidCallback`
  func code(from callback: URL) throws(OAuthError) -> String {
    guard callback.scheme?.lowercased() == callbackScheme.lowercased(),
      let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems
    else { throw .invalidCallback }
    func value(_ name: String) -> String? { items.first { $0.name == name }?.value }

    // 다른 요청의 답이나 위조된 주소를 받지 않는다
    guard value("state") == state else { throw .invalidCallback }
    if let iss = value("iss"), !issuers.contains(iss) { throw .invalidCallback }
    if let error = value("error") {
      throw error == "access_denied" ? .cancelled : .invalidCallback
    }
    guard let code = value("code"), !code.isEmpty else { throw .invalidCallback }
    return code
  }

  /// 32바이트 암호학적 무작위 값을 패딩 없는 base64url(43자)로
  private static func randomToken() -> String {
    SymmetricKey(size: .bits256).withUnsafeBytes { base64URL($0) }
  }

  private static func base64URL(_ bytes: some Sequence<UInt8>) -> String {
    Data(bytes).base64EncodedString()
      .replacing("+", with: "-")
      .replacing("/", with: "_")
      .replacing("=", with: "")
  }
}

nonisolated enum OAuthError: Error, Sendable {
  /// 사용자가 브라우저를 닫았거나 거절했다. 안내하지 않는다
  case cancelled
  /// 돌아온 주소가 이 요청의 답이 아니거나 제공자가 오류를 줬다
  case invalidCallback
}
