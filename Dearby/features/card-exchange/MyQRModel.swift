import Observation
import SwiftUI

/// 내 QR의 상태와 코드 흐름(서버 card-exchange.md "QR 교환" 흐름):
/// * 보이는 동안에만 코드를 만든다. 먼저 골라 둘 명함(`GET /v1/cards/suggested`)을 받아 두고 `POST /v1/card-exchange-codes`로 코드를 받는다
/// * 코드는 60초이고, 끝나기 조금 전에 새 코드를 받는다. 받지 못하면 `failed`가 되어 화면이 "새로 고침"을 보인다
/// * 떠 있는 동안 코드 상태(`GET …/current`)를 가끔 물어 찍혔으면(`USED`) 누가 내 명함을 받았는지 남기고 바로 새 코드를 받는다.
///   찍은 사람의 명함은 저절로 오지 않는다: 그 사람이 "나도 명함 주기"를 하면 받은 명함 목록에 생긴다
/// * 건넬 명함이나 만난 곳을 바꾸면 새 코드를 받는다(코드는 명함 · 활동에 묶여 있다)
/// * 보이지 않게 되면 안 쓴 코드를 끈다(`DELETE …/current`)
@Observable
final class MyQRModel {
  enum Phase: Equatable {
    /// 명함을 고르거나 코드를 받는 중
    case preparing
    /// 코드가 살아 있다. `deadline`에 새 코드로 바뀐다(기기 시계 기준)
    case active(deadline: Date)
    /// 코드를 받지 못했다(통신 끊김 등)
    case failed(String)
  }

  /// 내 QR을 찍은 사람과 그 교환의 두 기록
  struct Redeemed: Equatable {
    /// 그 사이 탈퇴했으면 nil
    let person: CardPerson?
    /// 그 사람에게서 받은 명함. 그 사람이 "나도 명함 주기"를 하면 생긴다(전에 받은 적이 있으면 처음부터 있다)
    var receivedCardId: String?
    let givenCardId: String?
    /// 찍은 뒤에 그 사람이 명함을 줬다(받은 명함이 처음에는 없다가 생겼다)
    var gaveBack = false
    /// 가입하지 않은 사람이 웹에서 받았다(명함을 줄 수 없고 프로필로 가는 길도 없다)
    var isGuest = false
    /// 그 자리에서 건넨 명함을 거뒀다
    var isWithdrawn = false
  }

  private(set) var phase = Phase.preparing
  private(set) var image: UIImage?
  /// 건넬 명함. 아직 받지 못했으면 nil
  private(set) var card: ProfileCard?
  /// 만난 곳으로 남을 활동. 없으면 활동 밖에서 건넨다
  private(set) var activity: MetActivity?
  var redeemed: Redeemed?
  private(set) var isWithdrawing = false
  /// 찍혀서 상대가 내 명함을 받았을 때, 그리고 그 뒤 상대가 명함을 줬는지 기다리는 동안 가끔 부른다
  /// (받은 명함 목록을 새로 읽어 `noteReceived`로 알려 준다)
  @ObservationIgnored var onRedeemed: (() -> Void)?

  @ObservationIgnored private var isVisible = false
  @ObservationIgnored private var loop: Task<Void, Never>?

  /// 코드가 바뀌기 이만큼 전에 새 코드를 받는다(찍는 순간 죽은 코드가 떠 있지 않게)
  private static let renewEarly: TimeInterval = 3
  private static let lifetime: TimeInterval = 60
  private static let pollInterval = Duration.seconds(2.5)

  /// 미리보기 · 가짜 데이터용
  init(
    phase: Phase = .preparing, image: UIImage? = nil, card: ProfileCard? = nil,
    activity: MetActivity? = nil, redeemed: Redeemed? = nil
  ) {
    self.phase = phase
    self.image = image
    self.card = card
    self.activity = activity
    self.redeemed = redeemed
  }

  // MARK: 보임

  /// QR이 보이기 시작했다: 코드를 만든다
  func appear(using session: SessionStore) {
    guard !isVisible else { return }
    isVisible = true
    restart(using: session)
  }

  /// QR이 보이지 않게 됐다(다른 탭 · 안쪽 화면 · 찍기 · 앱이 뒤로 감): 안 쓴 코드를 끈다
  func disappear(using session: SessionStore) {
    guard isVisible else { return }
    isVisible = false
    let running = loop
    loop = nil
    running?.cancel()
    phase = .preparing
    image = nil
    // 가던 코드 만들기가 끝난 뒤에 끈다(끄기가 먼저 닿으면 뒤에 만들어진 코드가 살아남는다)
    Task {
      await running?.value
      try? await session.send(APIRequest(method: .delete, path: "/v1/card-exchange-codes/current"))
    }
  }

  /// 로그아웃 · 계정 바뀜: 고른 명함과 활동을 잊는다
  func reset() {
    loop?.cancel()
    loop = nil
    isVisible = false
    phase = .preparing
    image = nil
    card = nil
    activity = nil
    redeemed = nil
  }

  // MARK: 바꾸기

  func choose(_ card: ProfileCard, using session: SessionStore) {
    guard card.id != self.card?.id else { return }
    self.card = card
    if isVisible { restart(using: session) }
  }

  func choose(_ activity: MetActivity?, using session: SessionStore) {
    guard activity?.id != self.activity?.id else { return }
    self.activity = activity
    if isVisible { restart(using: session) }
  }

  /// "새로 고침": 코드를 다시 받는다
  func refresh(using session: SessionStore) {
    if isVisible { restart(using: session) }
  }

  /// 명함 목록이 바뀌었다(이름을 고쳤거나 지웠다): 고른 명함을 새 목록의 것으로 맞추고, 지워졌으면 다시 고르게 비운다
  func sync(with cards: [ProfileCard]) {
    guard let current = card, !cards.isEmpty else { return }
    card = cards.first { $0.id == current.id }
  }

  /// 받은 명함 목록을 새로 읽었다: 방금 찍은 사람이 명함을 줬으면(새 코드로 바뀐 뒤에는 코드 상태로 알 수 없다) 알림 카드를 바꾼다
  func noteReceived(_ items: [ReceivedCard]) {
    guard let current = redeemed, current.receivedCardId == nil,
      let handle = current.person?.handle,
      let card = items.first(where: { $0.profile.handle == handle })
    else { return }
    redeemed?.receivedCardId = card.id
    redeemed?.gaveBack = true
  }

  // MARK: 거두기

  /// 방금 찍은 사람에게 건넨 명함을 거둔다(`DELETE /v1/given-cards/{id}`). 실패하면 문구를 돌려준다
  func withdraw(using session: SessionStore) async -> String? {
    guard let id = redeemed?.givenCardId, !isWithdrawing else { return nil }
    isWithdrawing = true
    defer { isWithdrawing = false }
    do {
      try await session.send(APIRequest(method: .delete, path: "/v1/given-cards/\(id)"))
    } catch let error as APIError where error.status == 404 {
      // 그 사이 상대가 받은 명함을 뺐다: 건넨 기록이 이미 없다
    } catch is CancellationError {
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch {
      return "거두지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
    if redeemed?.givenCardId == id { redeemed?.isWithdrawn = true }
    return nil
  }

  // MARK: 코드

  private func restart(using session: SessionStore) {
    loop?.cancel()
    phase = .preparing
    image = nil
    loop = Task { await run(using: session) }
  }

  private func run(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn { return showFixture() }
    #endif
    while !Task.isCancelled {
      do {
        if card == nil {
          var query: [URLQueryItem] = []
          if let activity { query.append(URLQueryItem(name: "activityId", value: activity.id)) }
          let suggested: ProfileCard = try await session.send(
            APIRequest(method: .get, path: "/v1/cards/suggested", query: query))
          try Task.checkCancellation()
          if card == nil { card = suggested }
        }
        let issued: ExchangeCode = try await session.send(
          APIRequest(
            method: .post, path: "/v1/card-exchange-codes",
            body: ExchangeCodeBody(cardId: card?.id, activityId: activity?.id)))
        try Task.checkCancellation()
        // 서버 시각과 기기 시각이 어긋나 있어도 60초를 넘기지 않고, 너무 짧게 잡지도 않는다
        let remaining = min(Self.lifetime, max(10, issued.expiresAt.timeIntervalSinceNow))
        let deadline = Date.now.addingTimeInterval(remaining - Self.renewEarly)
        image = DearbyQRCode.image(for: CardExchangeLink.text(code: issued.code))
        phase = .active(deadline: deadline)
        try await watch(until: deadline, using: session)
      } catch is CancellationError {
        return
      } catch SessionError.signedOut {
        return
      } catch let error as APIError where error.status == 404 && error.code == "CARD_NOT_FOUND" {
        // 고른 명함이 지워졌다: 먼저 골라 둘 명함을 다시 받는다
        guard card != nil else { return fail(error) }
        card = nil
      } catch let error as APIError where error.status == 404 && error.code == nil {
        // 고른 활동이 없어졌다: 활동 없이 건넨다
        guard activity != nil else { return fail(error) }
        activity = nil
      } catch {
        return fail(error)
      }
    }
  }

  /// 코드가 끝날 때까지 상태를 묻는다. 찍혔으면 남기고 바로 돌아가 새 코드를 받게 한다.
  /// 끝나는 순간에도 한 번 더 물어 마지막 틈에 찍힌 것을 놓치지 않는다. 상태를 묻지 못한 것(통신 끊김)은 넘어간다
  private func watch(until deadline: Date, using session: SessionStore) async throws {
    var polls = 0
    while true {
      // 방금 찍은 사람이 명함을 줬는지는 새 코드의 상태로 알 수 없어 5초쯤마다 받은 명함 목록을 다시 읽게 한다
      polls += 1
      if polls % 2 == 0, let redeemed, redeemed.receivedCardId == nil, !redeemed.isGuest {
        onRedeemed?()
      }
      let left = deadline.timeIntervalSinceNow
      if left > 0 {
        try await Task.sleep(for: min(Self.pollInterval, .seconds(left)))
      }
      let state: ExchangeCodeState?
      do {
        state = try await session.send(
          APIRequest(method: .get, path: "/v1/card-exchange-codes/current"))
      } catch is CancellationError {
        throw CancellationError()
      } catch SessionError.signedOut {
        throw SessionError.signedOut
      } catch {
        state = nil
      }
      try Task.checkCancellation()
      if let state {
        if state.isUsed {
          redeemed = Redeemed(
            person: state.redeemedBy, receivedCardId: state.receivedCardId,
            givenCardId: state.givenCardId, isGuest: state.redeemedByGuest == true)
          onRedeemed?()
          return
        }
        if !state.isActive { return }
      }
      if left <= 0 { return }
    }
  }

  #if DEBUG
    /// 가짜 상태: 코드를 받지 않고 QR · 찍힘 · 받지 못함을 그대로 보인다
    private func showFixture() {
      let list = DebugFixtures.decode(DebugFixtures.cards, as: ProfileCardList.self).items
      if card == nil { card = list.last }
      switch DebugFixtures.value("QR") {
      case "failed":
        phase = .failed("새 코드를 받지 못했어요")
      case "preparing":
        phase = .preparing
      case let state:
        image = DearbyQRCode.image(
          for: CardExchangeLink.text(code: "Zq3vN0c0u1w8mJ2m7s7xk0o6V9H0b1iJYt8k3pC5rXA"))
        phase = .active(deadline: .now.addingTimeInterval(53))
        if state == "guest" {
          redeemed = Redeemed(
            person: nil, receivedCardId: nil, givenCardId: "g", isGuest: true)
        }
        if state == "redeemed" || state == "gave" {
          activity = MetActivity(id: "a", name: "1일차", programName: "테크 컨퍼런스 2026")
          redeemed = Redeemed(
            person: CardPerson(handle: "harin", name: "하린", imageUrl: nil),
            receivedCardId: state == "gave" ? "3d06a2bf-7862-4ed9-9901-0162a95e4559" : nil,
            givenCardId: "g", gaveBack: state == "gave")
        }
      }
    }
  #endif

  private func fail(_ error: Error) {
    image = nil
    phase = .failed(
      (error as? APIError)?.status == 429
        ? "요청이 너무 많아요. 잠시 뒤 새로 고침해 주세요" : "새 코드를 받지 못했어요")
  }
}
