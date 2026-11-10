import Foundation

/// 로그인한 세션의 토큰
nonisolated struct SessionTokens: Codable, Equatable, Sendable {
  var accessToken: String
  /// 한 번 쓰면 서버가 폐기하고 새 쌍을 준다(회전)
  var refreshToken: String
  var userID: String
  /// 이 기기 시계로 access token을 새로 받아야 할 때. 모르면 nil이고 그때는 401을 받고서 refresh한다
  var accessTokenRenewAt: Date?

  /// 서버가 준 쌍. access token(JWT)의 수명(`exp` − `iat`, 지금 1분)을 받은 때부터 세어 10초 일찍 새로 받는다.
  /// 서버 시각(`exp`)을 기기 시계와 바로 비교하지 않아 기기 시계가 틀려도 refresh가 잦아지지 않는다.
  init(accessToken: String, refreshToken: String, userID: String, receivedAt: Date = .now) {
    self.accessToken = accessToken
    self.refreshToken = refreshToken
    self.userID = userID
    accessTokenRenewAt = Self.lifetime(ofJWT: accessToken).map {
      receivedAt.addingTimeInterval($0 - 10)
    }
  }

  /// 미리 새로 받을 때가 지났는지. 서명은 확인하지 않는다(서버가 한다)
  var shouldRenewAccessToken: Bool {
    accessTokenRenewAt.map { $0 <= .now } ?? false
  }

  private static func lifetime(ofJWT token: String) -> TimeInterval? {
    let parts = token.split(separator: ".")
    guard parts.count == 3 else { return nil }
    var payload = String(parts[1]).replacing("-", with: "+").replacing("_", with: "/")
    payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
    guard let data = Data(base64Encoded: payload),
      let claims = try? JSONDecoder().decode(Claims.self, from: data),
      claims.exp > claims.iat
    else { return nil }
    return claims.exp - claims.iat
  }

  private nonisolated struct Claims: Decodable, Sendable {
    let exp: TimeInterval
    let iat: TimeInterval
  }
}
