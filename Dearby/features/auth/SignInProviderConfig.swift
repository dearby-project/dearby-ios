import Foundation

/// 로그인 제공자의 공개 client id. 빌드 설정 `DEARBY_GOOGLE_CLIENT_ID`(와 짝인 `DEARBY_GOOGLE_URL_SCHEME`) ·
/// `DEARBY_DISCORD_CLIENT_ID`가 Info.plist(`DearbyGoogleClientID` · `DearbyGoogleURLScheme` · `DearbyDiscordClientID`)로 들어온다. 비어 있으면 그 버튼을 숨긴다(README "로그인").
/// Apple은 번들 id로 동작해 값이 없다.
nonisolated struct SignInProviderConfig: Sendable {
  /// Google OAuth 클라이언트(유형 iOS) id: `<번호>-<값>.apps.googleusercontent.com`. URL 스킴 설정이 짝이 아니면 nil
  let googleClientID: String?
  /// 디스코드 앱의 Client ID(숫자)
  let discordClientID: String?

  static let current = SignInProviderConfig(infoDictionary: Bundle.main.infoDictionary ?? [:])

  init(infoDictionary: [String: Any]) {
    func value(_ key: String) -> String? {
      guard let text = infoDictionary[key] as? String, !text.isEmpty else { return nil }
      return text
    }
    // SDK는 URL 스킴이 Info.plist에 없으면 예외로 앱을 멈추므로, client id와 짝이 맞을 때만 켠다
    let google = value("DearbyGoogleClientID").flatMap {
      $0.hasSuffix(Self.googleSuffix) ? $0 : nil
    }
    googleClientID = google.flatMap {
      Self.callbackScheme(forClientID: $0) == value("DearbyGoogleURLScheme") ? $0 : nil
    }
    discordClientID = value("DearbyDiscordClientID").flatMap {
      $0.allSatisfy(\.isASCIIDigit) ? $0 : nil
    }
  }

  /// Google iOS 클라이언트의 콜백 URL 스킴(client id의 앞부분을 붙인 값, Google이 iOS 유형에 정한 모양)
  private static func callbackScheme(forClientID clientID: String) -> String {
    "com.googleusercontent.apps." + clientID.dropLast(googleSuffix.count)
  }

  private static let googleSuffix = ".apps.googleusercontent.com"
}

extension Character {
  nonisolated fileprivate var isASCIIDigit: Bool { isASCII && isNumber }
}
