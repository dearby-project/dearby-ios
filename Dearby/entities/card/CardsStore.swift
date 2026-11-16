import Foundation
import Observation

/// 내 명함 목록(`GET /v1/cards/me`)과 만들기 · 고치기 · 지우기. 앱 루트가 하나 가지고 명함 탭의 QR · 찍기 · 내 명함 관리가 함께 쓴다.
/// 서버는 처음 읽을 때 빈 기본 명함을 만들어 주므로 받은 목록은 늘 한 장 이상이다. 프로필이 없으면 모든 경로가 404라 `failed`다
/// (프로필이 없는 화면은 `MyProfileStore`가 먼저 가른다)
@Observable
final class CardsStore {
  enum Status: Equatable {
    /// 아직 묻지 않았다(로그아웃 상태 포함)
    case unknown
    case loading
    case loaded([ProfileCard])
    case failed
  }

  private(set) var status: Status = .unknown
  /// 만들기 · 고치기 · 지우기가 가는 중(한 번에 하나만 보낸다)
  private(set) var isUpdating = false
  @ObservationIgnored private let session: SessionStore
  /// 목록이 바뀔 때마다 올린다. 묻기를 시작한 뒤 저장이 끝났으면 늦게 온 옛 답은 버린다
  @ObservationIgnored private var generation = 0

  init(session: SessionStore) {
    self.session = session
  }

  var cards: [ProfileCard] {
    if case .loaded(let cards) = status { cards } else { [] }
  }

  /// 다시 묻는다. 묻는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다
  func load() async {
    #if DEBUG
      if DebugFixtures.isOn {
        status = .loaded(DebugFixtures.decode(DebugFixtures.cards, as: ProfileCardList.self).items)
        return
      }
    #endif
    guard let userID = session.userID else { return reset() }
    let started = generation
    // 이미 보이는 목록은 다시 묻는 동안에도 그대로 둔다
    if case .loaded = status {} else { status = .loading }
    let next: Status
    do {
      let list: ProfileCardList = try await session.send(
        APIRequest(method: .get, path: "/v1/cards/me"))
      next = .loaded(list.items)
    } catch {
      // 취소는 실패가 아니다. 보이던 목록은 그대로 두고, 불러오는 중이던 표시만 되돌린다
      if error is CancellationError {
        if status == .loading { status = .unknown }
        return
      }
      if case .loaded = status { return }
      next = .failed
    }
    if session.userID == userID, generation == started { status = next }
  }

  func reset() {
    generation += 1
    status = .unknown
  }

  /// 명함을 만든다(`original`이 nil, `POST /v1/cards`) 또는 보낸 칸만 고친다(`PATCH /v1/cards/{id}`).
  /// 기본 명함이 바뀌면 다른 명함도 달라지므로 저장 뒤 목록을 다시 받는다
  func save(_ body: CardBody, replacing original: ProfileCard?) async throws {
    guard !isUpdating else { throw ProfileUpdateError.busy }
    isUpdating = true
    defer { isUpdating = false }
    let userID = session.userID
    let request =
      if let original {
        APIRequest(method: .patch, path: "/v1/cards/\(original.id)", body: body)
      } else {
        APIRequest(method: .post, path: "/v1/cards", body: body)
      }
    let _: ProfileCard = try await session.send(request)
    guard session.userID == userID else { return }
    generation += 1
    await load()
  }

  /// 명함을 지운다(`DELETE /v1/cards/{id}?moveTo=&revoke=`). 이미 없으면(404 `CARD_NOT_FOUND`) 지운 것으로 본다.
  /// 건넨 기록이 있는데 정하지 않았으면 409 `CARD_IN_USE`를 던진다
  func delete(_ card: ProfileCard, choice: CardDeletionChoice) async throws {
    guard !isUpdating else { throw ProfileUpdateError.busy }
    isUpdating = true
    defer { isUpdating = false }
    let userID = session.userID
    var query: [URLQueryItem] = []
    switch choice {
    case .none: break
    case .moveTo(let id): query.append(URLQueryItem(name: "moveTo", value: id))
    case .revoke: query.append(URLQueryItem(name: "revoke", value: "true"))
    }
    do {
      try await session.send(
        APIRequest(method: .delete, path: "/v1/cards/\(card.id)", query: query))
    } catch let error as APIError where error.code == "CARD_NOT_FOUND" && query.isEmpty {}
    guard session.userID == userID else { return }
    generation += 1
    await load()
  }
}

/// 명함을 저장 · 지우지 못했을 때 사용자에게 보이는 문구
nonisolated enum CardFailure {
  static let fallback = "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"

  static func message(for error: Error) -> String {
    switch error {
    case ProfileUpdateError.busy: return "저장하고 있어요. 잠시 뒤 다시 시도해 주세요"
    case APIError.transport: return "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError:
      switch (error.status, error.code) {
      case (_, "CARD_LIMIT_REACHED"): return "명함은 \(CardLimits.cards)장까지 만들 수 있어요"
      case (_, "DEFAULT_CARD_REQUIRED"): return "기본 명함은 지울 수 없어요. 다른 명함을 기본으로 정한 뒤 지워 주세요"
      case (_, "CARD_ITEM_NOT_IN_PROFILE"): return "프로필에서 지운 항목이 있어요. 다시 골라 주세요"
      case (_, "CARD_NOT_FOUND"): return "이미 지운 명함이에요"
      case (400, _): return error.detail ?? "입력한 내용을 확인해 주세요"
      case (429, _): return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
      default: return fallback
      }
    default: return fallback
    }
  }

  /// 건넨 기록이 있는 명함을 정하지 않고 지웠다: 받은 사람들에게 무엇을 보일지 고르게 한다
  static func isInUse(_ error: Error) -> Bool {
    (error as? APIError)?.code == "CARD_IN_USE"
  }
}
