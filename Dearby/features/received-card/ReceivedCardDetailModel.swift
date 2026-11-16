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
