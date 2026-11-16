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
  /// 끝났을 때 토스트로 알릴 글
  var notice: String?

  init(activityID: String) {
    self.activityID = activityID
  }

  var items: [ContactListItem] {
    if case .loaded(let items) = list { items } else { [] }
  }

  // MARK: 불러오기

  /// 내 공유 상태와(켰으면) 목록, 먼저 골라 둘 명함을 받는다. 줄의 공개 프로필 요약과 건넨 명함 이름은 목록에 실려 온다
  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        loadFixture()
        return
      }
    #endif
    async let state = Self.myState(activityID: activityID, using: session)
    async let card: Void = loadSuggested(using: session)
    if let state = try? await state { mine = state }
    await loadList(using: session)
    await card
  }

  /// 처음 들어가면 묻기에 켜지도 끄지도 않고 답했다(`PATCH {asked: true}`). 못 남겨도 화면은 그대로 둔다
  func markAsked(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    let state: MyContactShare? = try? await session.send(
      APIRequest(
        method: .patch, path: "/v1/my-activities/\(activityID)/contact-share",
        body: ContactShareAskedBody()))
    if let state { mine = state }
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
        case .disabled: "호스트가 연락처 공유를 껐어요"
        case .notParticipant: "참여가 확정된 사람만 쓸 수 있어요"
        default: nil
        }
      }
      return shown ? "켜지 못했어요. 잠시 뒤 다시 시도해 주세요" : "끄지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  // MARK: 명함 건네기

  /// 그 사람에게 나갈(또는 이미 건넨) 내 명함 이름. 모르면 nil
  func cardName(for item: ContactListItem) -> String? {
    if item.givenCardId != nil { return item.givenCardName }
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
        let givenID = item.givenCardId ?? "fixture-given-\(item.handle)"
        var row = item
        row.givenCardId = givenID
        row.givenCardName = (card ?? suggested)?.name
        replace(row)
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
        // 상대가 목록에서 빠졌다(끔 · 신청 취소 · 차단. 상대가 건 차단은 드러내지 않는다)
        remove(item)
        return "그 사이 목록에서 빠진 사람이에요"
      case (_, "USER_BLOCKED"):
        return BlockText.giveBlocked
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
    notice = "건넨 명함을 거뒀어요"
    return nil
  }

  /// 차단한 사람을 뺀다(차단하면 서로의 목록에서 빠진다. 다시 받아도 서버가 뺀다)
  func removeBlocked(_ handle: String) {
    guard case .loaded(let items) = list else { return }
    list = .loaded(items.filter { $0.handle.caseInsensitiveCompare(handle) != .orderedSame })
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
    var row = self
    row.givenCardId = givenCardId
    if givenCardId == nil { row.givenCardName = nil }
    return row
  }
}
