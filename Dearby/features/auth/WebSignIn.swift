import Foundation

/// Google 로그인(SDK 없이): 서버 nonce를 넣은 인가 코드 요청(PKCE)을 브라우저로 열고,
/// 돌아온 코드를 앱이 Google 토큰 주소에서 ID 토큰으로 바꾼다. iOS 유형 클라이언트라 client secret이 없다.
/// 서버에는 ID 토큰과 nonce만 보낸다(auth.md "구글"). ID 토큰의 `aud`는 iOS client id다.
nonisolated enum GoogleWebSignIn {
  static func authorization(clientID: String, callbackScheme: String, nonce: String)
    -> OAuthAuthorization
  {
    OAuthAuthorization(
      endpoint: URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!,
      issuers: ["https://accounts.google.com", "accounts.google.com"],
      clientID: clientID, callbackScheme: callbackScheme, redirectPath: "/oauth2redirect",
      extraQuery: [
        URLQueryItem(name: "scope", value: "openid email profile"),
        URLQueryItem(name: "nonce", value: nonce),
        // 로그아웃한 뒤 다른 계정으로 들어올 수 있게 늘 계정을 고르게 한다
        URLQueryItem(name: "prompt", value: "select_account"),
      ])
  }

  /// 인가 코드를 ID 토큰으로 바꾼다(`https://oauth2.googleapis.com/token`)
  static func idToken(
    code: String, authorization: OAuthAuthorization, clientID: String,
    session: URLSession = .shared
  ) async throws -> String {
    var form = URLComponents()
    form.queryItems = [
      URLQueryItem(name: "grant_type", value: "authorization_code"),
      URLQueryItem(name: "code", value: code),
      URLQueryItem(name: "client_id", value: clientID),
      URLQueryItem(name: "redirect_uri", value: authorization.redirectURI),
      URLQueryItem(name: "code_verifier", value: authorization.codeVerifier),
    ]
    var request = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
    request.httpMethod = "POST"
    request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
    // 폼 본문에서 `+`는 공백이라 따로 바꾼다
    request.httpBody = Data(
      (form.percentEncodedQuery ?? "").replacing("+", with: "%2B").utf8)

    let (data, response) = try await session.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200,
      let token = try? JSONDecoder().decode(TokenResponse.self, from: data)
    else { throw OAuthError.invalidCallback }
    return token.idToken
  }

  private nonisolated struct TokenResponse: Decodable, Sendable {
    let idToken: String

    enum CodingKeys: String, CodingKey {
      case idToken = "id_token"
    }
  }
}

/// 디스코드 로그인(PKCE, auth.md "디스코드"): 인가 코드와 verifier · redirect URI를 서버가 디스코드와 바꾼다
nonisolated enum DiscordWebSignIn {
  static func authorization(clientID: String) -> OAuthAuthorization {
    OAuthAuthorization(
      endpoint: URL(string: "https://discord.com/oauth2/authorize")!,
      issuers: ["https://discord.com"],
      clientID: clientID, callbackScheme: "discord-\(clientID)",
      redirectPath: "/authorize/callback",
      extraQuery: [URLQueryItem(name: "scope", value: "openid identify email")])
  }
}
