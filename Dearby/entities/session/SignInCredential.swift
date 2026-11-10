import AuthenticationServices
import Foundation

/// 로그인 제공자. 값은 서버 경로의 이름과 같다(`/v1/auth/{provider}`)
nonisolated enum SignInProvider: String, Sendable {
  case apple
  case google
  case discord
}

/// 제공자에게 받은 증표. 서버 auth.md의 제공자별 로그인 본문과 같다
nonisolated enum SignInCredential: Sendable {
  /// identity token, nonce(받은 그대로), authorization code, 첫 인가 때만 오는 이름
  case apple(idToken: String, nonce: String, code: String?, displayName: String?)
  case google(idToken: String, nonce: String)
  /// PKCE 인가 코드. `redirectURI`는 인가 요청에 넣은 값과 글자 하나까지 같아야 한다
  case discord(code: String, codeVerifier: String, redirectURI: String)

  /// Apple이 준 자격에서 만든다. identity token이 없으면 nil. 이름은 첫 인가 때만 온다
  nonisolated static func apple(_ credential: ASAuthorizationAppleIDCredential, nonce: String)
    -> SignInCredential?
  {
    guard let idToken = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) })
    else { return nil }
    let code = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
    let displayName = credential.fullName
      .map { PersonNameComponentsFormatter.localizedString(from: $0, style: .default) }
      .flatMap { $0.isEmpty ? nil : $0 }
    return .apple(idToken: idToken, nonce: nonce, code: code, displayName: displayName)
  }

  var provider: SignInProvider {
    switch self {
    case .apple: .apple
    case .google: .google
    case .discord: .discord
    }
  }

  /// JSON 본문. 비어 있는 선택 칸은 빠진다
  var body: any Encodable & Sendable {
    switch self {
    case .apple(let idToken, let nonce, let code, let displayName):
      AppleBody(idToken: idToken, nonce: nonce, code: code, displayName: displayName)
    case .google(let idToken, let nonce):
      GoogleBody(idToken: idToken, nonce: nonce)
    case .discord(let code, let codeVerifier, let redirectURI):
      DiscordBody(code: code, codeVerifier: codeVerifier, redirectUri: redirectURI)
    }
  }

  private nonisolated struct AppleBody: Encodable, Sendable {
    let idToken: String
    let nonce: String
    let code: String?
    let displayName: String?
  }

  private nonisolated struct GoogleBody: Encodable, Sendable {
    let idToken: String
    let nonce: String
  }

  private nonisolated struct DiscordBody: Encodable, Sendable {
    let code: String
    let codeVerifier: String
    let redirectUri: String
  }
}
