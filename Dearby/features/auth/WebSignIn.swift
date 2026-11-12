import Foundation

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
