import Foundation
import Observation

/// 받은 명함 목록(연락처함, `GET /v1/received-cards`). 앱에 하나 있고 QR 탭 · 연락처 탭 · 상세가 함께 쓴다.
/// 서버 순서(처음 만난 때가 최근인 순)를 그대로 쓰고 쪽 나누기는 없다
@Observable
final class ReceivedCardsStore {
  enum Status: Equatable {
    /// 아직 묻지 않았다(로그아웃 상태 포함)
    case idle
    case loading
    case loaded
    case failed
  }

  private(set) var status: Status = .idle
  private(set) var items: [ReceivedCard] = []
  private(set) var failureMessage: String?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var loadedFor: String?

  /// 미리보기 · 가짜 데이터용
  init(items: [ReceivedCard]? = nil) {
    if let items {
      self.items = items
      status = .loaded
    }
  }

  /// 다시 받는다. 실패했으면 false. 보이던 목록은 실패해도 그대로 둔다
  @discardableResult
  func load(using session: SessionStore) async -> Bool {
    #if DEBUG
      if DebugFixtures.isOn {
        let list = DebugFixtures.decode(DebugFixtures.receivedCards, as: ReceivedCardList.self)
        items = DebugFixtures.value("RECEIVED") == "empty" ? [] : list.items
        status = .loaded
        return true
      }
    #endif
    guard let userID = session.userID else {
      reset()
      return true
    }
    if loadedFor != userID { reset() }
    generation += 1
    let started = generation
    if status != .loaded { status = .loading }
    let result: Result<[ReceivedCard], any Error> = await Task {
      do {
        let list: ReceivedCardList = try await session.send(
          APIRequest(method: .get, path: "/v1/received-cards"))
        return .success(list.items)
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation, session.userID == userID else { return true }
    switch result {
    case .success(let received):
      items = received
      loadedFor = userID
      status = .loaded
      failureMessage = nil
      return true
    case .failure(let error):
      if status != .loaded {
        status = .failed
        failureMessage = LoadFailure.message(for: error, subject: "받은 명함")
      }
      return false
    }
  }

  /// 상세에서 고친 명함(메모 · 만난 활동)이나 방금 받은 명함을 목록에 반영한다. 없던 명함은 맨 앞에 둔다
  func apply(_ card: ReceivedCard) {
    generation += 1
    if let index = items.firstIndex(where: { $0.id == card.id }) {
      items[index] = card
    } else if status == .loaded {
      items.insert(card, at: 0)
    }
  }

  /// 뺀 명함을 목록에서 지운다
  func remove(id: String) {
    generation += 1
    items.removeAll { $0.id == id }
  }

  func reset() {
    generation += 1
    loadedFor = nil
    status = .idle
    items = []
    failureMessage = nil
  }
}
