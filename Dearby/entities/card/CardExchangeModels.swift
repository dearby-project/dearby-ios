import Foundation

// QR 교환(서버 card-exchange.md "QR 교환"). QR에는 연락처가 아니라 60초 동안 한 번만 쓸 수 있는 코드를 넣는다

/// 코드 만들기(`POST /v1/card-exchange-codes`)의 응답. `code`는 이 응답에 한 번만 나온다
nonisolated struct ExchangeCode: Decodable, Sendable {
  let code: String
  let expiresAt: Date
}

/// 코드 만들기 본문. nil인 칸은 보내지 않는다: 명함을 빼면 서버가 먼저 골라 둘 명함을 쓰고, 활동을 빼면 활동 밖에서 건네는 것이다
nonisolated struct ExchangeCodeBody: Encodable, Sendable {
  var cardId: String?
  var activityId: String?
}

/// 내가 가장 최근에 만든 코드의 상태(`GET /v1/card-exchange-codes/current`).
/// `status`는 `ACTIVE` · `USED` · `EXPIRED` · `NONE`이고 `USED`일 때만 누가 찍었는지가 온다
nonisolated struct ExchangeCodeState: Decodable, Sendable {
  let status: String
  /// 찍은 사람. 그 사이 탈퇴했으면 nil
  let redeemedBy: CardPerson?
  /// 내가 그 사람에게서 받은 명함의 id
  let receivedCardId: String?
  /// 내가 그 사람에게 건넨 명함의 id(거둘 때 쓴다)
  let givenCardId: String?

  var isUsed: Bool { status == "USED" }
  var isActive: Bool { status == "ACTIVE" }
}

/// 교환(`POST /v1/card-exchanges`) 본문. `cardId`를 빼면 서버가 먼저 골라 둘 명함을 건넨다
nonisolated struct CardExchangeBody: Encodable, Sendable {
  let code: String
  var cardId: String?
}

/// QR의 내용: 웹 주소이고 코드는 주소의 조각(`#` 뒤)에 넣는다(`https://<웹 주소>/x#<code>`).
/// 브라우저는 조각을 서버에 보내지 않아 Dearby가 없는 사람이 찍어도 코드가 접근 기록에 남지 않는다
nonisolated enum CardExchangeLink {
  static let path = "/x"

  static func text(code: String, webOrigin: URL = AppConfig.current.webOrigin) -> String {
    var components = URLComponents()
    components.scheme = webOrigin.scheme
    components.host = webOrigin.host()
    components.port = webOrigin.port
    components.path = path
    components.fragment = code
    return components.string ?? "\(webOrigin.absoluteString)\(path)#\(code)"
  }

  /// 찍은 글에서 코드를 꺼낸다. 이 앱의 웹 주소(`/x`)가 아니거나 코드 모양(URL에 그대로 쓰는 글자)이 아니면 nil
  static func code(from scanned: String, webOrigin: URL = AppConfig.current.webOrigin) -> String? {
    guard
      let components = URLComponents(
        string: scanned.trimmingCharacters(in: .whitespacesAndNewlines)),
      let host = components.host, host.lowercased() == webOrigin.host()?.lowercased(),
      components.path == path || components.path == path + "/",
      let code = components.fragment, (16...256).contains(code.utf8.count),
      code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") })
    else { return nil }
    return code
  }
}

/// 교환 · 코드 만들기가 실패했을 때 사용자에게 보이는 문구
nonisolated enum CardExchangeFailure {
  static func message(for error: Error) -> String {
    switch error {
    case APIError.transport: return "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError:
      switch (error.status, error.code) {
      case (_, "CARD_EXCHANGE_CODE_INVALID"):
        return "쓸 수 없는 QR이에요. 상대 화면의 새 QR을 다시 찍어 주세요"
      case (_, "CARD_EXCHANGE_SELF"): return "내 QR이에요. 상대의 QR을 찍어 주세요"
      case (_, "PROFILE_NOT_FOUND"): return "프로필을 만든 뒤 교환할 수 있어요"
      case (_, "CARD_NOT_FOUND"): return "고른 명함을 찾을 수 없어요. 명함을 다시 골라 주세요"
      case (429, _): return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
      default: return "교환하지 못했어요. 잠시 뒤 다시 시도해 주세요"
      }
    default: return "교환하지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }
}
