import Foundation

/// 연결된 로그인 하나(`GET /v1/identities/me`, 서버 auth.md "내 계정"). 끊은 연결은 오지 않는다.
/// `provider`는 문자열로 받아 앱이 모르는 제공자가 와도 목록 전체를 읽을 수 있게 한다
nonisolated struct Identity: Decodable, Equatable, Sendable {
  let provider: String
  let email: String?
  let displayName: String?

  var signInProvider: SignInProvider? { SignInProvider(rawValue: provider) }
}

nonisolated struct IdentityList: Decodable, Sendable {
  let items: [Identity]
}

extension SignInProvider {
  /// 화면에 보이는 이름
  nonisolated var displayName: String {
    switch self {
    case .apple: "Apple"
    case .google: "Google"
    case .discord: "Discord"
    }
  }

  /// 로그인 시트와 같은 순서
  nonisolated static let displayOrder: [SignInProvider] = [.apple, .google, .discord]
}
