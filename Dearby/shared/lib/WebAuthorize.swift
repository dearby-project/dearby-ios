import AuthenticationServices
import SwiftUI

extension WebAuthenticationSession {
  /// 인가 주소를 시스템 인증 브라우저로 열고 돌아온 주소에서 인가 코드를 꺼낸다(로그인 · GitHub 연결이 함께 쓴다).
  /// 사용자가 브라우저를 닫거나 거절하면 `OAuthError.cancelled`
  func code(for authorization: OAuthAuthorization) async throws -> String {
    let callback: URL
    do {
      callback = try await authenticate(
        using: authorization.url, callback: .customScheme(authorization.callbackScheme),
        preferredBrowserSession: nil, additionalHeaderFields: [:])
    } catch ASWebAuthenticationSessionError.canceledLogin {
      throw OAuthError.cancelled
    }
    return try authorization.code(from: callback)
  }
}
