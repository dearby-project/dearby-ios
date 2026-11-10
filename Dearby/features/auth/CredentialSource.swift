import AuthenticationServices
import SwiftUI

/// 제공자에게 증표(`SignInCredential`)를 받는 데까지만 한다. 로그인과 연결 추가(서버 auth.md "연결")가 같은 증표를 쓰고,
/// 어느 쪽으로 보낼지는 부르는 쪽이 정한다. 사용자가 취소하면 `OAuthError.cancelled`를 던진다.
/// 로그인 시트의 Apple은 시스템 버튼이라 `apple()`을 쓰지 않고 `SignInCredential.apple(_:nonce:)`만 나눠 쓴다
struct CredentialSource {
  let session: SessionStore
  let webAuthenticationSession: WebAuthenticationSession
  let authorizationController: AuthorizationController
  var config = SignInProviderConfig.current

  /// 빌드 설정에 client id가 있어 증표를 받을 수 있는 제공자(Apple은 늘)
  func isConfigured(_ provider: SignInProvider) -> Bool {
    switch provider {
    case .apple: true
    case .google: config.googleClientID != nil && config.googleCallbackScheme != nil
    case .discord: config.discordClientID != nil
    }
  }

  func credential(for provider: SignInProvider) async throws -> SignInCredential {
    switch provider {
    case .apple: return try await apple()
    case .google:
      guard let clientID = config.googleClientID, let scheme = config.googleCallbackScheme
      else { throw OAuthError.invalidCallback }
      return try await google(clientID: clientID, callbackScheme: scheme)
    case .discord:
      guard let clientID = config.discordClientID else { throw OAuthError.invalidCallback }
      return try await discord(clientID: clientID)
    }
  }

  /// 누를 때 nonce를 받아 시스템 Apple 창을 연다(서버 문서대로 해시하지 않고 그대로 넣는다)
  func apple() async throws -> SignInCredential {
    let nonce = try await session.nonce(for: .apple)
    let request = ASAuthorizationAppleIDProvider().createRequest()
    request.requestedScopes = [.fullName, .email]
    request.nonce = nonce
    let result: ASAuthorizationResult
    do {
      result = try await authorizationController.performRequest(request)
    } catch let error as ASAuthorizationError where error.code == .canceled {
      throw OAuthError.cancelled
    }
    guard case .appleID(let credential) = result,
      let signIn = SignInCredential.apple(credential, nonce: nonce)
    else { throw OAuthError.invalidCallback }
    return signIn
  }

  func google(clientID: String, callbackScheme: String) async throws -> SignInCredential {
    let nonce = try await session.nonce(for: .google)
    let authorization = GoogleWebSignIn.authorization(
      clientID: clientID, callbackScheme: callbackScheme, nonce: nonce)
    let code = try await authorize(authorization)
    let idToken = try await GoogleWebSignIn.idToken(
      code: code, authorization: authorization, clientID: clientID)
    return .google(idToken: idToken, nonce: nonce)
  }

  func discord(clientID: String) async throws -> SignInCredential {
    let authorization = DiscordWebSignIn.authorization(clientID: clientID)
    let code = try await authorize(authorization)
    return .discord(
      code: code, codeVerifier: authorization.codeVerifier,
      redirectURI: authorization.redirectURI)
  }

  /// 인가 주소를 시스템 인증 브라우저로 열고 돌아온 주소에서 인가 코드를 꺼낸다
  private func authorize(_ authorization: OAuthAuthorization) async throws -> String {
    let callback: URL
    do {
      callback = try await webAuthenticationSession.authenticate(
        using: authorization.url, callback: .customScheme(authorization.callbackScheme),
        preferredBrowserSession: nil, additionalHeaderFields: [:])
    } catch ASWebAuthenticationSessionError.canceledLogin {
      throw OAuthError.cancelled
    }
    return try authorization.code(from: callback)
  }
}
