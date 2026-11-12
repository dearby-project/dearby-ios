import AuthenticationServices
import GoogleSignIn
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
    case .google: config.googleClientID != nil
    case .discord: config.discordClientID != nil
    }
  }

  func credential(for provider: SignInProvider) async throws -> SignInCredential {
    switch provider {
    case .apple: return try await apple()
    case .google:
      guard let clientID = config.googleClientID else { throw OAuthError.invalidCallback }
      return try await google(clientID: clientID)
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

  /// 누를 때 nonce를 받아 Google SDK 창을 연다. 돌아온 주소는 앱의 `onOpenURL`이 SDK에 넘긴다
  @MainActor
  func google(clientID: String) async throws -> SignInCredential {
    guard let presenting = Self.topViewController() else { throw OAuthError.invalidCallback }
    let nonce = try await session.nonce(for: .google)
    GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
    let result: GIDSignInResult
    do {
      result = try await GIDSignIn.sharedInstance.signIn(
        withPresenting: presenting, hint: nil, additionalScopes: nil, nonce: nonce)
    } catch let error as NSError
      where error.domain == kGIDSignInErrorDomain && error.code == GIDSignInError.canceled.rawValue
    {
      throw OAuthError.cancelled
    }
    // 서버에는 ID 토큰만 보내므로, SDK가 키체인에 남기는 Google 인증 상태는 바로 지운다
    GIDSignIn.sharedInstance.signOut()
    guard let idToken = result.user.idToken?.tokenString else { throw OAuthError.invalidCallback }
    return .google(idToken: idToken, nonce: nonce)
  }

  /// SDK가 창을 올릴 맨 위 화면(로그인 시트가 열려 있으면 그 시트)
  @MainActor
  private static func topViewController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap(\.windows)
      .first(where: \.isKeyWindow)
    var top = window?.rootViewController
    while let presented = top?.presentedViewController { top = presented }
    return top
  }

  func discord(clientID: String) async throws -> SignInCredential {
    let authorization = DiscordWebSignIn.authorization(clientID: clientID)
    let code = try await webAuthenticationSession.code(for: authorization)
    return .discord(
      code: code, codeVerifier: authorization.codeVerifier,
      redirectURI: authorization.redirectURI)
  }
}
