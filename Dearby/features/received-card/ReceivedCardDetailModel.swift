import Observation
import SwiftUI

/// 받은 명함 하나(`GET /v1/received-cards/{id}`)와 받은 사람의 기록 고치기(메모 · 만난 활동) · 빼기.
/// 볼 때마다 건넨 사람의 지금 프로필로 만들어지므로 화면이 나타날 때마다 다시 받는다
@Observable
final class ReceivedCardDetailModel {
  enum Status: Equatable {
    case loading
    case loaded(ReceivedCard)
    /// 내가 받은 기록이 아니거나 뺐거나 건넨 사람이 탈퇴했다(404 `RECEIVED_CARD_NOT_FOUND`)
    case notFound
    case failed
  }

  let id: String
  private(set) var status: Status
  private(set) var isWorking = false
  var failure: String?
  /// 주기 · 바꾸기 · 거두기가 끝났을 때 토스트로 알릴 글
  var notice: String?
  /// "나도 명함 주기"로 나갈 명함: 서버가 먼저 골라 둘 명함(`GET /v1/cards/suggested`)이고, 고르기 시트에서 바꾸면 그 명함이다
  private(set) var cardToGive: ProfileCard?
  /// 고르기 시트에서 직접 골랐다(그때만 `cardId`를 보낸다. 아니면 서버가 고르게 본문 없이 보낸다)
  @ObservationIgnored private var didChooseCard = false
  /// 고친 명함을 목록에 반영한다
  @ObservationIgnored var onChange: ((ReceivedCard) -> Void)?

  /// `initial`은 목록의 한 줄이나 방금 교환해 받은 명함. 있으면 받는 동안 그것을 먼저 보인다
  init(id: String, initial: ReceivedCard? = nil) {
    self.id = id
    status = initial.map(Status.loaded) ?? .loading
  }

  var card: ReceivedCard? {
    if case .loaded(let card) = status { card } else { nil }
  }

  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        let list = DebugFixtures.decode(DebugFixtures.receivedCards, as: ReceivedCardList.self)
        status = list.items.first { $0.id == id }.map(Status.loaded) ?? .notFound
        return
      }
    #endif
    do {
      let card: ReceivedCard = try await session.send(
        APIRequest(method: .get, path: "/v1/received-cards/\(id)"))
      status = .loaded(card)
      onChange?(card)
    } catch let error as APIError where error.status == 404 || error.status == 400 {
      status = .notFound
    } catch is CancellationError {
    } catch {
      // 보이던 명함이 있으면 그대로 둔다
      if case .loaded = status { return }
      status = .failed
    }
  }

  // MARK: 나도 명함 주기

  /// 나갈 명함을 미리 받아 단추 옆에 이름을 보인다. 받지 못하면 이름 없이 둔다(누르면 서버가 고른다)
  func loadCardToGive(using session: SessionStore) async {
    guard cardToGive == nil else { return }
    #if DEBUG
      if DebugFixtures.isOn {
        cardToGive =
          DebugFixtures.decode(DebugFixtures.cards, as: ProfileCardList.self).items.first
        return
      }
    #endif
    var query: [URLQueryItem] = []
    if let activityID = card?.activity?.id {
      query.append(URLQueryItem(name: "activityId", value: activityID))
    }
    let suggested: ProfileCard? = try? await session.send(
      APIRequest(method: .get, path: "/v1/cards/suggested", query: query))
    if cardToGive == nil { cardToGive = suggested }
  }

  /// 고르기 시트에서 고른 명함. 아직 건네지 않았으면 나갈 명함만 바꾸고, 이미 건넸으면 그 명함으로 바꾼다
  func choose(_ chosen: ProfileCard, using session: SessionStore) {
    cardToGive = chosen
    didChooseCard = true
    if card?.givenCard != nil { give(using: session) }
  }

  /// 나도 명함 주기 · 건넨 명함 바꾸기(`PUT /v1/received-cards/{id}/given-card`). 응답의 받은 명함에 `givenCard`가 온다
  func give(using session: SessionStore) {
    guard !isWorking else { return }
    isWorking = true
    let body = GiveCardBody(cardId: didChooseCard ? cardToGive?.id : nil)
    let wasGiven = card?.givenCard != nil
    Task {
      defer { isWorking = false }
      do {
        let updated: ReceivedCard = try await session.send(
          APIRequest(method: .put, path: "/v1/received-cards/\(id)/given-card", body: body))
        status = .loaded(updated)
        onChange?(updated)
        notice = wasGiven ? "건넨 명함을 바꿨어요" : "\(updated.profile.name)님에게 명함을 줬어요"
      } catch SessionError.signedOut {
      } catch is CancellationError {
      } catch APIError.transport {
        failure = "인터넷 연결을 확인하고 다시 시도해 주세요"
      } catch let error as APIError {
        switch (error.status, error.code) {
        case (_, "RECEIVED_CARD_NOT_FOUND"): status = .notFound
        case (_, "USER_BLOCKED"): failure = BlockText.giveBlocked
        case (_, "CARD_NOT_FOUND"):
          cardToGive = nil
          didChooseCard = false
          failure = "고른 명함을 찾을 수 없어요. 명함을 다시 골라 주세요"
        case (429, _): failure = "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
        default: failure = "명함을 주지 못했어요. 잠시 뒤 다시 시도해 주세요"
        }
      } catch {
        failure = "명함을 주지 못했어요. 잠시 뒤 다시 시도해 주세요"
      }
    }
  }

  /// 건넨 명함을 거둔다(`DELETE /v1/given-cards/{id}`). 거둔 뒤에는 `givenCard`가 없어져 "나도 명함 주기"가 다시 나온다
  func withdrawGiven(using session: SessionStore) {
    guard let givenID = card?.givenCard?.id, !isWorking else { return }
    isWorking = true
    Task {
      do {
        try await session.send(APIRequest(method: .delete, path: "/v1/given-cards/\(givenID)"))
      } catch let error as APIError where error.status == 404 {
        // 상대가 그 사이 받은 명함을 뺐다: 건넨 기록이 이미 없다
      } catch SessionError.signedOut {
        isWorking = false
        return
      } catch {
        isWorking = false
        failure = "거두지 못했어요. 잠시 뒤 다시 시도해 주세요"
        return
      }
      isWorking = false
      didChooseCard = false
      notice = "건넨 명함을 거뒀어요"
      await load(using: session)
    }
  }

  // MARK: 메모 · 만난 곳

  /// 메모를 저장한다(빈 글이면 비운다). 성공하면 true
  func saveMemo(_ memo: String, using session: SessionStore) async -> String? {
    await patch(ReceivedCardPatch(memo: memo), using: session)
  }

  /// 만난 활동을 붙이거나(`activity`) 뗀다(nil)
  func setActivity(_ activity: MetActivity?, using session: SessionStore) {
    Task {
      if let message = await patch(
        ReceivedCardPatch(activityId: .some(activity?.id)), using: session)
      {
        failure = message
      }
    }
  }

  /// 고치고 실패했으면 문구를 돌려준다
  private func patch(_ body: ReceivedCardPatch, using session: SessionStore) async -> String? {
    guard !isWorking else { return "저장하고 있어요. 잠시 뒤 다시 시도해 주세요" }
    isWorking = true
    defer { isWorking = false }
    do {
      let card: ReceivedCard = try await session.send(
        APIRequest(method: .patch, path: "/v1/received-cards/\(id)", body: body))
      status = .loaded(card)
      onChange?(card)
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch let error as APIError {
      switch (error.status, error.code) {
      case (_, "MET_ACTIVITY_NOT_PARTICIPATED"): return "내가 참가한 활동만 붙일 수 있어요"
      case (404, _):
        status = .notFound
        return nil
      case (400, _): return error.detail ?? "입력한 내용을 확인해 주세요"
      default: return "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"
      }
    } catch {
      return "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  /// 받은 명함을 뺀다(`DELETE /v1/received-cards/{id}`). 메모도 함께 사라지고 되살릴 수 없다. 뺐으면 true
  func remove(using session: SessionStore) async -> Bool {
    guard !isWorking else { return false }
    isWorking = true
    defer { isWorking = false }
    do {
      try await session.send(APIRequest(method: .delete, path: "/v1/received-cards/\(id)"))
      return true
    } catch let error as APIError where error.status == 404 {
      return true
    } catch SessionError.signedOut {
      return false
    } catch {
      failure = "빼지 못했어요. 잠시 뒤 다시 시도해 주세요"
      return false
    }
  }
}
