import Foundation
import Observation

/// 건넨 명함 하나(서버 card-exchange.md "건넨 명함"): 받은 사람(게스트면 nil)과 지금 건넨 내 명함(거뒀으면 nil)
nonisolated struct GivenCard: Decodable, Identifiable, Hashable, Sendable {
  let id: String
  let receiver: CardPerson?
  let guest: Bool
  var cardId: String?
  let metAt: Date
  let activity: MetActivity?
  let givenAt: Date

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    receiver = try container.decodeIfPresent(CardPerson.self, forKey: .receiver)
    guest = try container.decodeIfPresent(Bool.self, forKey: .guest) ?? (receiver == nil)
    cardId = try container.decodeIfPresent(String.self, forKey: .cardId)
    metAt = try container.decode(Date.self, forKey: .metAt)
    activity = try container.decodeIfPresent(MetActivity.self, forKey: .activity)
    givenAt = try container.decode(Date.self, forKey: .givenAt)
  }

  private enum CodingKeys: String, CodingKey {
    case id, receiver, guest, cardId, metAt, activity, givenAt
  }
}

nonisolated struct GivenCardList: Decodable, Sendable {
  let items: [GivenCard]
}

nonisolated struct GivenCardPatch: Encodable, Sendable {
  let cardId: String
}

/// 건넨 명함 목록(`GET /v1/given-cards`, 마지막으로 건넨 때가 최근인 순). 바꾸기 `PATCH /v1/given-cards/{id}`, 거두기 `DELETE`
@Observable
final class GivenCardsStore {
  enum Status: Equatable {
    case loading
    case loaded
    case failed(String)
  }

  private(set) var status: Status = .loading
  private(set) var items: [GivenCard] = []
  private(set) var busyID: String?

  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        items = DebugFixtures.decode(DebugFixtures.givenCards, as: GivenCardList.self).items
        status = .loaded
        return
      }
    #endif
    do {
      let list: GivenCardList = try await session.send(
        APIRequest(method: .get, path: "/v1/given-cards"))
      items = list.items
      status = .loaded
    } catch {
      if items.isEmpty { status = .failed(LoadFailure.message(for: error, subject: "건넨 명함")) }
    }
  }

  /// 그 사람에게 건넨 명함을 다른 내 명함으로 바꾼다(거둔 기록이면 다시 건넨다)
  func change(_ id: String, to cardID: String, using session: SessionStore) async throws {
    busyID = id
    defer { busyID = nil }
    #if DEBUG
      if !DebugFixtures.isOn {
        try await session.send(
          APIRequest(
            method: .patch, path: "/v1/given-cards/\(id)", body: GivenCardPatch(cardId: cardID)))
      }
    #else
      try await session.send(
        APIRequest(
          method: .patch, path: "/v1/given-cards/\(id)", body: GivenCardPatch(cardId: cardID)))
    #endif
    if let index = items.firstIndex(where: { $0.id == id }) { items[index].cardId = cardID }
  }

  /// 거둔다. 기록은 `cardId: nil`로 남는다
  func withdraw(_ id: String, using session: SessionStore) async throws {
    busyID = id
    defer { busyID = nil }
    #if DEBUG
      if !DebugFixtures.isOn {
        try await session.send(APIRequest(method: .delete, path: "/v1/given-cards/\(id)"))
      }
    #else
      try await session.send(APIRequest(method: .delete, path: "/v1/given-cards/\(id)"))
    #endif
    if let index = items.firstIndex(where: { $0.id == id }) { items[index].cardId = nil }
  }

  static func failureMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.code == "CARD_NOT_FOUND": "없어진 명함이에요"
    default: "바꾸지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }
}
