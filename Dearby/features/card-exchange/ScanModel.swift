import Observation
import SwiftUI

/// 찍은 코드 하나(확인 시트가 이것으로 뜬다)
struct ScannedCode: Identifiable, Equatable {
  let id = UUID()
  let code: String
}

/// 찍기의 상태와 교환 흐름(서버 card-exchange.md "교환"): 건넬 명함은 먼저 골라 둘 명함(`GET /v1/cards/suggested`)으로 골라져 있고,
/// QR에서 코드를 읽으면 확인 시트가 뜨고 "교환" 한 번으로 `POST /v1/card-exchanges`를 부른다.
/// 못 쓰는 코드(400)는 까닭을 가르지 않으므로 다시 찍게 한다. 프로필 · 내 명함이 틀린 경우에는 코드가 쓰이지 않아 같은 코드로 다시 보낼 수 있다
@Observable
final class ScanModel {
  /// 건넬 명함. 아직 받지 못했으면 nil(그대로 교환하면 서버가 먼저 골라 둘 명함을 건넨다)
  private(set) var card: ProfileCard?
  /// 찍어서 확인을 기다리는 코드
  var pending: ScannedCode?
  private(set) var isExchanging = false
  private(set) var errorMessage: String?
  /// 이 코드로는 다시 보낼 수 없다(못 쓰는 코드 · 내 코드): 다시 찍어야 한다
  private(set) var needsRescan = false
  var toast: ToastMessage?
  @ObservationIgnored private var lastRejected: (text: String, at: Date)?

  /// 미리보기 · 가짜 데이터용
  init(card: ProfileCard? = nil, pending: ScannedCode? = nil, errorMessage: String? = nil) {
    self.card = card
    self.pending = pending
    self.errorMessage = errorMessage
  }

  func loadCard(using session: SessionStore) async {
    guard card == nil else { return }
    #if DEBUG
      if DebugFixtures.isOn {
        card = DebugFixtures.decode(DebugFixtures.cards, as: ProfileCardList.self).items.first
        return
      }
    #endif
    let suggested: ProfileCard? = try? await session.send(
      APIRequest(method: .get, path: "/v1/cards/suggested"))
    if card == nil { card = suggested }
  }

  func choose(_ card: ProfileCard) {
    self.card = card
    if !needsRescan { errorMessage = nil }
  }

  /// 명함 목록이 바뀌었다: 고른 명함을 새 목록의 것으로 맞춘다(지워졌으면 비운다)
  func sync(with cards: [ProfileCard]) {
    guard let current = card, !cards.isEmpty else { return }
    card = cards.first { $0.id == current.id }
  }

  /// 카메라가 읽은 글. Dearby의 교환 QR이면 확인 시트를 띄우고, 아니면 같은 글은 3초에 한 번만 알린다
  func scanned(_ text: String) {
    guard pending == nil else { return }
    if let code = CardExchangeLink.code(from: text) {
      errorMessage = nil
      needsRescan = false
      pending = ScannedCode(code: code)
      UINotificationFeedbackGenerator().notificationOccurred(.success)
    } else {
      if let lastRejected, lastRejected.text == text, lastRejected.at.timeIntervalSinceNow > -3 {
        return
      }
      lastRejected = (text, .now)
      toast = ToastMessage("Dearby의 명함 QR이 아니에요")
    }
  }

  /// 링크로 받은 코드(기기 카메라로 QR을 찍어 앱이 열렸을 때). 찍은 뒤와 같은 확인 시트를 띄운다
  func receive(code: String) {
    errorMessage = nil
    needsRescan = false
    pending = ScannedCode(code: code)
  }

  /// "교환": 성공하면 방금 받은 명함을 돌려준다
  func exchange(using session: SessionStore) async -> ReceivedCard? {
    guard let pending, !isExchanging else { return nil }
    isExchanging = true
    errorMessage = nil
    defer { isExchanging = false }
    do {
      return try await session.send(
        APIRequest(
          method: .post, path: "/v1/card-exchanges",
          body: CardExchangeBody(code: pending.code, cardId: card?.id)))
    } catch is CancellationError {
      return nil
    } catch SessionError.signedOut {
      self.pending = nil
      return nil
    } catch {
      let code = (error as? APIError)?.code
      needsRescan = code == "CARD_EXCHANGE_CODE_INVALID" || code == "CARD_EXCHANGE_SELF"
      // 고른 명함이 지워졌으면 비워 서버가 고르게 한다
      if code == "CARD_NOT_FOUND" { card = nil }
      errorMessage = CardExchangeFailure.message(for: error)
      return nil
    }
  }

  func reset() {
    card = nil
    pending = nil
    errorMessage = nil
    needsRescan = false
  }
}
