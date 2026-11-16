import Foundation
import Observation

/// 한 활동의 참가자 목록(서버 contact-share.md, 계약 02 "참가자 목록에서 공유"): 내 공유 상태 · 목록 · 목록에서 명함 건네기.
/// 화면마다 하나씩 만들어 쓴다. 목록은 나도 켜야 보이고(서로 켠 사람끼리), 끄거나 신청을 취소하면 그 즉시 목록에서 빠진다
@Observable
final class ContactListStore {
  enum ListStatus: Equatable {
    case loading
    case loaded([ContactListItem])
    /// 내가 목록에 나 보이기를 켜지 않았다(409 `CONTACT_SHARE_OFF`)
    case off
    /// 활동이 끝나고 30일이 지나 닫혔다(409 `CONTACT_LIST_CLOSED`)
    case closed
    /// 호스트가 껐다(409 `CONTACT_SHARE_DISABLED`)
    case disabled
    /// 확정된 참가자가 아니다(신청을 취소했거나 거절됐다)
    case notParticipant
    case failed(String)
  }

  let activityID: String
  private(set) var mine: MyContactShare?
  private(set) var list: ListStatus = .loading
  /// 켜기 · 끄기가 가는 중
  private(set) var isSwitching = false
  /// 건네기 · 바꾸기 · 거두기가 가는 중인 사람(핸들)
  private(set) var busyHandle: String?
  /// 서버가 먼저 골라 둘 명함(`GET /v1/cards/suggested?activityId=`). 줄마다 따로 고르지 않았으면 이 명함이 나간다
  private(set) var suggested: ProfileCard?
  /// 건네기 전에 줄에서 직접 고른 명함(핸들마다)
  private(set) var chosen: [String: ProfileCard] = [:]
  /// 건넨 기록 id → 지금 건넨 내 명함 id(`GET /v1/given-cards`). 목록은 건넨 기록 id만 주므로 명함 이름을 여기서 찾는다
  private(set) var givenCardIDs: [String: String] = [:]
  /// 줄의 공개 프로필 요약(`GET /v1/profiles/{handle}`, 토큰 없이). 줄이 보일 때 한 번씩 받는다
  private(set) var profiles: [String: PublicProfile] = [:]
  @ObservationIgnored private var requestedProfiles: Set<String> = []
  /// 끝났을 때 토스트로 알릴 글
  var notice: String?

  init(activityID: String) {
    self.activityID = activityID
  }

  var items: [ContactListItem] {
    if case .loaded(let items) = list { items } else { [] }
  }

  // MARK: 불러오기

  /// 내 공유 상태와(켰으면) 목록, 건넨 기록, 먼저 골라 둘 명함을 받는다
  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        loadFixture()
        return
      }
    #endif
    async let state = Self.myState(activityID: activityID, using: session)
    async let given: Void = loadGivenCards(using: session)
    async let card: Void = loadSuggested(using: session)
    if let state = try? await state { mine = state }
    await loadList(using: session)
    _ = await (given, card)
  }

  /// 줄의 공개 프로필을 받아 둔다(직업 · 소개 요약). 못 받으면 요약 없이 그린다
  func loadProfile(handle: String, using session: SessionStore) async {
    guard !requestedProfiles.contains(handle) else { return }
    requestedProfiles.insert(handle)
    #if DEBUG
      if DebugFixtures.isOn {
        profiles[handle] = DebugFixtures.publicProfile(handle: handle).map {
          DebugFixtures.decode($0, as: PublicProfile.self)
        }
        return
      }
    #endif
    guard HandleRule.isValid(handle) else { return }
    do {
      profiles[handle] = try await session.sendPublic(
        APIRequest(method: .get, path: "/v1/profiles/\(handle)"))
    } catch let error as APIError where error.status == 404 {
      // 없는 프로필: 다시 묻지 않는다
    } catch {
      // 취소됐거나 못 받았다: 다음에 줄이 보일 때 다시 묻는다
      requestedProfiles.remove(handle)
    }
  }

  /// 활동 상세가 `참가자` 줄을 둘지 묻는다(로그인한 사용자만. 로그아웃 상태면 `SessionError.signedOut`)
  static func myState(activityID: String, using session: SessionStore) async throws
    -> MyContactShare
  {
    #if DEBUG
      if DebugFixtures.isOn {
        return DebugFixtures.decode(DebugFixtures.myContactShare(), as: MyContactShare.self)
      }
    #endif
    return try await session.send(
      APIRequest(method: .get, path: "/v1/my-activities/\(activityID)/contact-share"))
  }

  private func loadList(using session: SessionStore) async {
    if let mine {
      if !mine.enabled {
        list = .disabled
        return
      }
      if !mine.participant {
        list = .notParticipant
        return
      }
      if mine.closed {
        list = .closed
        return
      }
      if !mine.shown {
        list = .off
        return
      }
    }
    if case .loaded = list {} else { list = .loading }
    do {
      let page: ContactList = try await session.send(
        APIRequest(method: .get, path: "/v1/activities/\(activityID)/contact-list"))
      list = .loaded(page.items)
    } catch is CancellationError {
    } catch SessionError.signedOut {
      list = .failed("로그인이 필요해요")
    } catch {
      if let status = Self.listStatus(for: error) {
        list = status
      } else if case .loaded = list {
        // 보이던 목록을 둔다
      } else {
        list = .failed(LoadFailure.message(for: error, subject: "참가자 목록"))
      }
    }
  }

  private func loadGivenCards(using session: SessionStore) async {
    guard
      let given: GivenCardList = try? await session.send(
        APIRequest(method: .get, path: "/v1/given-cards"))
    else { return }
    givenCardIDs = Dictionary(
      given.items.compactMap { item in item.cardId.map { (item.id, $0) } },
      uniquingKeysWith: { first, _ in first })
  }

  private func loadSuggested(using session: SessionStore) async {
    let card: ProfileCard? = try? await session.send(
      APIRequest(
        method: .get, path: "/v1/cards/suggested",
        query: [URLQueryItem(name: "activityId", value: activityID)]))
    if let card { suggested = card }
  }

  /// 목록 · 켜기 · 건네기의 409가 뜻하는 목록 상태
  private static func listStatus(for error: Error) -> ListStatus? {
    guard let error = error as? APIError else { return nil }
    return switch error.code {
    case "CONTACT_SHARE_OFF": .off
    case "CONTACT_LIST_CLOSED": .closed
    case "CONTACT_SHARE_DISABLED": .disabled
    case "NOT_PARTICIPANT": .notParticipant
    default: nil
    }
  }

  // MARK: 목록에 나 보이기

  /// 켜거나(`PUT`) 끈다(`DELETE`). 끄면 그 즉시 목록에서 빠지고, 이미 건넨 명함은 그대로다. 실패하면 문구를 돌려준다
  func setShown(_ shown: Bool, using session: SessionStore) async -> String? {
    guard !isSwitching else { return nil }
    isSwitching = true
    defer { isSwitching = false }
    #if DEBUG
      if DebugFixtures.isOn {
        DebugFixtures.contactShareShown = shown
        loadFixture()
        return nil
      }
    #endif
    do {
      let state: MyContactShare = try await session.send(
        APIRequest(
          method: shown ? .put : .delete, path: "/v1/my-activities/\(activityID)/contact-share"))
      mine = state
      await loadList(using: session)
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch {
      if let status = Self.listStatus(for: error) {
        list = status
        return switch status {
        case .closed: "목록이 닫혀서 켤 수 없어요"
        case .disabled: "호스트가 참가자 목록을 껐어요"
        case .notParticipant: "확정된 참가자만 목록에 보일 수 있어요"
        default: nil
        }
      }
      return shown ? "켜지 못했어요. 잠시 뒤 다시 시도해 주세요" : "끄지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  // MARK: 명함 건네기

  /// 그 사람에게 나갈(또는 이미 건넨) 내 명함 이름. 모르면 nil
  func cardName(for item: ContactListItem, in cards: [ProfileCard]) -> String? {
    if let givenID = item.givenCardId {
      let cardID = givenCardIDs[givenID]
      return cards.first { $0.id == cardID }?.name
    }
    return (chosen[item.handle] ?? suggested)?.name
  }

  /// 줄의 `바꾸기`로 고른 명함. 아직 건네지 않았으면 나갈 명함만 바꾸고, 이미 건넸으면 그 명함으로 바꾼다
  func choose(_ card: ProfileCard, for item: ContactListItem, using session: SessionStore) async
    -> String?
  {
    chosen[item.handle] = card
    guard item.givenCardId != nil else { return nil }
    return await give(to: item, using: session)
  }

  /// 목록에서 명함 건네기(`POST /v1/activities/{id}/card-gifts`). 줄에서 직접 고르지 않았으면 `cardId` 없이 보내 서버가 고르게 한다.
  /// 응답은 그 사람의 목록 한 줄이다. 실패하면 문구를 돌려준다
  func give(to item: ContactListItem, using session: SessionStore) async -> String? {
    guard busyHandle == nil else { return nil }
    busyHandle = item.handle
    defer { busyHandle = nil }
    let card = chosen[item.handle]
    let wasGiven = item.givenCardId != nil
    #if DEBUG
      if DebugFixtures.isOn {
        let cardID = (card ?? suggested)?.id ?? ""
        let givenID = item.givenCardId ?? "fixture-given-\(item.handle)"
        givenCardIDs[givenID] = cardID
        replace(item, givenCardId: givenID)
        notice = wasGiven ? "건넨 명함을 바꿨어요" : "\(item.name)님에게 명함을 줬어요"
        return nil
      }
    #endif
    do {
      let row: ContactListItem = try await session.send(
        APIRequest(
          method: .post, path: "/v1/activities/\(activityID)/card-gifts",
          body: CardGiftBody(handle: item.handle, cardId: card?.id)))
      replace(row)
      await loadGivenCards(using: session)
      chosen[item.handle] = nil
      notice = wasGiven ? "건넨 명함을 바꿨어요" : "\(item.name)님에게 명함을 줬어요"
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch is CancellationError {
      return nil
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch let error as APIError {
      switch (error.status, error.code) {
      case (_, "CONTACT_NOT_IN_LIST"):
        // 상대가 목록에서 빠졌다(끔 · 신청 취소)
        remove(item)
        return "\(item.name)님이 목록에서 빠졌어요"
      case (_, "CARD_NOT_FOUND"):
        chosen[item.handle] = nil
        return "고른 명함을 찾을 수 없어요. 명함을 다시 골라 주세요"
      case (429, _):
        return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
      default:
        if let status = Self.listStatus(for: error) {
          list = status
          return nil
        }
        return "명함을 주지 못했어요. 잠시 뒤 다시 시도해 주세요"
      }
    } catch {
      return "명함을 주지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  /// 건넨 명함을 거둔다(`DELETE /v1/given-cards/{id}`). 거두면 그 줄은 다시 `명함 주기`가 된다
  func withdraw(from item: ContactListItem, using session: SessionStore) async -> String? {
    guard let givenID = item.givenCardId, busyHandle == nil else { return nil }
    busyHandle = item.handle
    defer { busyHandle = nil }
    #if DEBUG
      if DebugFixtures.isOn {
        replace(item, givenCardId: nil)
        notice = "건넨 명함을 거뒀어요"
        return nil
      }
    #endif
    do {
      try await session.send(APIRequest(method: .delete, path: "/v1/given-cards/\(givenID)"))
    } catch let error as APIError where error.status == 404 {
      // 상대가 그 사이 받은 명함을 뺐다: 건넨 기록이 이미 없다
    } catch SessionError.signedOut {
      return nil
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch {
      return "거두지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
    replace(item, givenCardId: nil)
    givenCardIDs[givenID] = nil
    notice = "건넨 명함을 거뒀어요"
    return nil
  }

  private func replace(_ row: ContactListItem) {
    guard case .loaded(var items) = list,
      let index = items.firstIndex(where: { $0.handle == row.handle })
    else { return }
    items[index] = row
    list = .loaded(items)
  }

  private func replace(_ item: ContactListItem, givenCardId: String?) {
    replace(item.with(givenCardId: givenCardId))
  }

  private func remove(_ item: ContactListItem) {
    guard case .loaded(let items) = list else { return }
    list = .loaded(items.filter { $0.handle != item.handle })
  }

  // MARK: 가짜 상태

  #if DEBUG
    private func loadFixture() {
      let state = DebugFixtures.decode(DebugFixtures.myContactShare(), as: MyContactShare.self)
      mine = state
      suggested = DebugFixtures.decode(DebugFixtures.cards, as: ProfileCardList.self).items.first
      if givenCardIDs.isEmpty {
        givenCardIDs = ["fixture-given-harin": "7c64f073-3891-4c6b-9ffe-50173c90fcc7"]
      }
      if !state.enabled {
        list = .disabled
      } else if !state.participant {
        list = .notParticipant
      } else if state.closed {
        list = .closed
      } else if !state.shown {
        list = .off
      } else if case .loaded = list {
      } else {
        list = .loaded(DebugFixtures.decode(DebugFixtures.contactList, as: ContactList.self).items)
      }
    }
  #endif
}

extension ContactListItem {
  /// 건넨 기록만 바꾼 줄(거두기 · 가짜 상태)
  nonisolated fileprivate func with(givenCardId: String?) -> ContactListItem {
    ContactListItem(
      handle: handle, name: name, imageUrl: imageUrl, selfRecorded: selfRecorded,
      givenCardId: givenCardId, receivedCardId: receivedCardId)
  }

  nonisolated fileprivate init(
    handle: String, name: String, imageUrl: String?, selfRecorded: Bool, givenCardId: String?,
    receivedCardId: String?
  ) {
    self.handle = handle
    self.name = name
    self.imageUrl = imageUrl
    self.selfRecorded = selfRecorded
    self.givenCardId = givenCardId
    self.receivedCardId = receivedCardId
  }
}
