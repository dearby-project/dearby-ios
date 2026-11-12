import Foundation

/// 로그인 제공자의 공개 client id. 빌드 설정 `DEARBY_GOOGLE_CLIENT_PREFIX` · `DEARBY_DISCORD_CLIENT_ID`가
/// Info.plist(`DearbyGoogleClientPrefix` · `DearbyDiscordClientID`)로 들어온다. 비어 있으면 그 버튼을 숨긴다(README "로그인").
/// Apple은 번들 id로 동작해 값이 없다.
nonisolated struct SignInProviderConfig: Sendable {
  /// Google OAuth 클라이언트(유형 iOS) id: `<번호>-<값>.apps.googleusercontent.com`(앞부분 하나에서 만든다)
  let googleClientID: String?
  /// 디스코드 앱의 Client ID(숫자)
  let discordClientID: String?

  static let current = SignInProviderConfig(infoDictionary: Bundle.main.infoDictionary ?? [:])

  init(infoDictionary: [String: Any]) {
    func value(_ key: String) -> String? {
      guard let text = infoDictionary[key] as? String, !text.isEmpty else { return nil }
      return text
    }
    // client id와 Info.plist의 URL 스킴이 같은 앞부분에서 나와 짝이 어긋날 수 없다.
    // 비면 스킴은 자리값(`com.googleusercontent.apps.`)이 되고 SDK를 부르지 않도록 버튼을 숨긴다
    googleClientID = value("DearbyGoogleClientPrefix").flatMap {
      $0.allSatisfy { $0.isASCII && ($0.isNumber || $0.isLetter || $0 == "-") }
        ? $0 + Self.googleSuffix : nil
    }
    discordClientID = value("DearbyDiscordClientID").flatMap {
      $0.allSatisfy(\.isASCIIDigit) ? $0 : nil
    }
  }

  private static let googleSuffix = ".apps.googleusercontent.com"
}

extension Character {
  nonisolated fileprivate var isASCIIDigit: Bool { isASCII && isNumber }
}
