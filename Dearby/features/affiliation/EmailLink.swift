import Foundation

/// Firebase 이메일 링크 로그인(서버 affiliation.md "소속": 프로필 이메일 인증과 같은 Firebase 이메일 링크, 웹 docs/flows/contact-verification.md).
/// 서버에 메일 서버가 없어 앱이 기관 주소로 Firebase 링크를 보내고, 링크의 1회용 코드(`oobCode`)로 로그인해 받은 ID 토큰을 서버에 보낸다.
/// SDK(FirebaseAuth)를 붙이지 않고 같은 일을 하는 Identity Toolkit REST(`accounts:sendOobCode` · `accounts:signInWithEmailLink` ·
/// `accounts:delete`)를 부른다. 키는 푸시와 같은 `GoogleService-Info.plist`의 `API_KEY`이고, 없으면(설정이 없는 빌드) 인증을 시작하지 않는다.
/// Firebase 로그인 상태는 남기지 않는다: 서버가 받은 뒤(또는 다시 해야 하는 오류 뒤) Firebase 사용자를 지운다(웹과 같다)
enum EmailLink {
  /// 받지 못했을 때 보일 문장
  struct Failure: Error, Equatable {
    let message: String
  }

  static let unavailable = Failure(message: "지금은 소속 인증을 할 수 없어요")

  /// 앱의 Firebase 설정이 있는지
  static var isAvailable: Bool {
    #if DEBUG
      if DebugFixtures.isOn { return true }
    #endif
    return apiKey != nil
  }

  /// 메일의 링크가 돌아올 주소(웹 주소의 `/verify-affiliation?organizationId=`, 웹 #253과 같다). 유니버설 링크로 앱이 받으면
  /// 코드와 조직을 꺼내 잇고, 앱이 없는 기기에서는 웹이 잇는다
  static func continueURL(organizationID: String) -> URL {
    AppConfig.current.webOrigin.appending(path: "verify-affiliation")
      .appending(queryItems: [URLQueryItem(name: "organizationId", value: organizationID)])
  }

  /// 기관 주소로 로그인 링크를 보낸다
  static func send(to email: String, organizationID: String) async throws(Failure) {
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    let body: [String: any Sendable] = [
      "requestType": "EMAIL_SIGNIN", "email": email,
      "continueUrl": continueURL(organizationID: organizationID).absoluteString,
      "canHandleCodeInApp": true,
      "iOSBundleId": Bundle.main.bundleIdentifier ?? "io.wid.dearby",
    ]
    _ = try await call("accounts:sendOobCode", body: body)
  }

  /// 링크의 코드로 로그인해 ID 토큰을 받는다. 주소가 링크를 받은 주소와 다르면 실패한다
  static func signIn(email: String, code: String) async throws(Failure) -> String {
    #if DEBUG
      if DebugFixtures.isOn {
        guard code != "expired" else {
          throw Failure(message: "링크가 만료됐거나 이미 쓰였어요. 인증 메일을 다시 받아 주세요")
        }
        return "fixture-id-token"
      }
    #endif
    let result = try await call(
      "accounts:signInWithEmailLink", body: ["email": email, "oobCode": code])
    guard let token = result["idToken"] as? String else {
      throw Failure(message: "인증하지 못했어요. 다시 시도해 주세요")
    }
    return token
  }

  /// 인증이 끝난 Firebase 사용자를 지운다. 실패해도 화면은 그대로 둔다(서버 문서 "한계")
  static func deleteUser(idToken: String) async {
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    _ = try? await call("accounts:delete", body: ["idToken": idToken])
  }

  /// 붙여 넣은 글이나 받은 주소에서 1회용 코드를 꺼낸다. 메일의 링크(`…/__/auth/action?…&oobCode=…`)이거나, 그 링크가 돌아온 주소
  /// (`…/verify-affiliation?…&oobCode=…`)이거나, 다른 주소의 `link` · `continueUrl` · `deep_link_id` 안에 든 링크다
  static func code(in text: String) -> String? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let components = URLComponents(string: trimmed), components.scheme != nil else {
      return nil
    }
    let items = components.queryItems ?? []
    if let code = items.first(where: { $0.name == "oobCode" })?.value, !code.isEmpty {
      return code
    }
    for name in ["link", "continueUrl", "deep_link_id"] {
      if let inner = items.first(where: { $0.name == name })?.value, let code = code(in: inner) {
        return code
      }
    }
    return nil
  }

  // MARK: 부르기

  nonisolated private static var apiKey: String? {
    guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
      let values = NSDictionary(contentsOfFile: path),
      let key = values["API_KEY"] as? String, !key.isEmpty
    else { return nil }
    return key
  }

  private static func call(_ method: String, body: [String: any Sendable]) async throws(Failure)
    -> [String: Any]
  {
    guard let key = apiKey,
      var components = URLComponents(
        string: "https://identitytoolkit.googleapis.com/v1/\(method)")
    else { throw unavailable }
    components.queryItems = [URLQueryItem(name: "key", value: key)]
    guard let url = components.url else { throw unavailable }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    // iOS 앱으로 제한한 키는 번들 id를 본다
    request.setValue(
      Bundle.main.bundleIdentifier ?? "io.wid.dearby", forHTTPHeaderField: "X-Ios-Bundle-Identifier"
    )
    let data: Data
    let response: URLResponse
    do {
      request.httpBody = try JSONSerialization.data(withJSONObject: body)
      (data, response) = try await URLSession.shared.data(for: request)
    } catch {
      throw Failure(message: "인터넷 연결을 확인하고 다시 시도해 주세요")
    }
    let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
      let error = json["error"] as? [String: Any]
      throw failure(error?["message"] as? String ?? "")
    }
    return json
  }

  /// Identity Toolkit의 오류 이름(`INVALID_OOB_CODE : …`처럼 뒤에 설명이 붙기도 한다)을 문장으로
  private static func failure(_ message: String) -> Failure {
    let name = message.split(separator: " ").first.map(String.init) ?? message
    switch name {
    case "INVALID_OOB_CODE", "EXPIRED_OOB_CODE":
      return Failure(message: "링크가 만료됐거나 이미 쓰였어요. 인증 메일을 다시 받아 주세요")
    case "INVALID_EMAIL":
      return Failure(message: "링크를 받은 이메일 주소를 확인해 주세요")
    case "TOO_MANY_ATTEMPTS_TRY_LATER", "QUOTA_EXCEEDED":
      return Failure(message: "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요")
    case "OPERATION_NOT_ALLOWED", "API_KEY_INVALID", "UNAUTHORIZED_DOMAIN", "INVALID_CONTINUE_URI":
      return unavailable
    default:
      return Failure(message: "인증하지 못했어요. 다시 시도해 주세요")
    }
  }
}
