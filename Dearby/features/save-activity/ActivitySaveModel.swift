import Foundation
import Observation

/// 활동 상세의 담기(서버 participation.md "담은 방식과 전이" · "고른 구분"): 내 기록 하나를 묻고(`GET /v1/my-activities/{id}`),
/// 지원함 · 찜으로 담거나 바꾸고(`PUT`), 뺀다(`DELETE`, 고른 구분과 단계 기록도 함께 지워진다).
/// 고른 구분 항목(`chosen`)도 여기 있다: 담긴 활동이면 기록의 `trackIds`로 채우고, 담긴 뒤 바꾸면 같은 담은 방식으로 다시 보낸다
/// (PUT은 전체 바꾸기라 늘 고른 구분을 함께 보낸다). 홈 내 활동 · 참여 이력은 다시 보일 때 다시 받으므로 따로 알리지 않는다
@Observable
final class ActivitySaveModel {
  let activityID: String
  /// 내 기록. nil이면 담지 않았다(로그아웃 포함). 캘린더에만 넣은 기록도 온다
  private(set) var record: MyActivity?
  /// 고른 구분 항목 id(묶음마다 하나까지)
  private(set) var chosen: Set<String> = []
  /// 담기 · 빼기를 보내는 중
  private(set) var isBusy = false
  /// 담기 · 빼기 · 구분 바꾸기가 실패했을 때 보일 글(화면이 토스트로 보인다)
  private(set) var failure: ToastMessage?
  /// 내 기록을 바꾸는 요청마다 늘린다. 늦게 온 옛 응답이 새 상태를 덮지 않게 한다
  @ObservationIgnored private var generation = 0

  init(activityID: String) {
    self.activityID = activityID
  }

  /// 내 활동(지원함 · 찜)에 담긴 방식. 담지 않았거나 캘린더에만 넣었으면 nil
  var saveType: MySaveType? {
    switch record?.saveType {
    case .applied: .applied
    case .bookmarked: .bookmarked
    default: nil
    }
  }

  /// 지원함에 선발 결과를 남겼다(빼면 함께 지워져 다시 담아도 돌아오지 않는다)
  var hasStageRecords: Bool {
    record?.saveType == .applied && record?.resolved.schedules.contains { $0.record != nil } == true
  }

  /// 내 기록을 다시 묻는다. 담지 않았으면(404) 기록이 없다. 다른 실패는 보이던 상태를 그대로 둔다
  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        if let json = DebugFixtures.myActivity(activityID: activityID) {
          apply(DebugFixtures.decode(json, as: MyActivity.self))
        }
        return
      }
    #endif
    guard let userID = session.userID else {
      record = nil
      return
    }
    do {
      let mine: MyActivity = try await session.send(APIRequest(method: .get, path: path))
      guard started == generation, session.userID == userID else { return }
      apply(mine)
    } catch let error as APIError where error.status == 404 {
      guard started == generation, session.userID == userID else { return }
      record = nil
    } catch {}
  }

  /// 지원함 · 찜으로 담거나 바꾼다
  func save(_ saveType: MySaveType, using session: SessionStore) async {
    await put(saveType, trackIDs: chosen, using: session)
  }

  /// 로그인 시트를 거쳐 이어 하는 담기: 다른 기기에서 이미 담았을 수 있어 먼저 묻고,
  /// 같은 방식으로 담겨 있으면 그대로 둔다. 여기서 고른 구분이 없으면 기록의 고른 구분을 지킨다
  func saveAfterLogin(_ saveType: MySaveType, using session: SessionStore) async {
    let picked = chosen
    await load(using: session)
    guard record?.saveType != saveType else { return }
    await put(
      saveType, trackIDs: picked.isEmpty ? Set(record?.trackIds ?? []) : picked, using: session)
  }

  /// 내 활동에서 뺀다. 화면의 고른 구분은 그대로 둔다(다시 담을 수 있게)
  func remove(using session: SessionStore) async {
    isBusy = true
    defer { isBusy = false }
    generation += 1
    let started = generation
    do {
      try await session.send(APIRequest(method: .delete, path: path))
      guard started == generation else { return }
      record = nil
    } catch {
      failure = ToastMessage.failure(ProfileSaveFailure.message(for: error))
    }
  }

  /// 구분을 고른다. 담긴 활동이면 같은 담은 방식으로 다시 보내고, 실패하면 기록의 고른 구분으로 되돌린다(false)
  @discardableResult
  func choose(_ trackIDs: Set<String>, using session: SessionStore) async -> Bool {
    chosen = trackIDs
    guard let record, record.saveType != .unknown else { return true }
    guard await put(record.saveType, trackIDs: trackIDs, using: session) else {
      chosen = Set(self.record?.trackIds ?? [])
      return false
    }
    return true
  }

  /// 선발 단계 결과를 남긴다(서버 participation.md "단계 기록", 계약 "본인 기록"). `optionID`가 nil이면 지워 대기로 되돌린다.
  /// 서버가 돌려준 내 활동으로 바꾼다. 실패하면 `failure`를 채우고 false
  @discardableResult
  func recordStage(scheduleID: String, optionID: String?, using session: SessionStore) async
    -> Bool
  {
    isBusy = true
    defer { isBusy = false }
    generation += 1
    let started = generation
    do {
      let mine = try await StageRecords.set(
        scheduleID: scheduleID, optionID: optionID, using: session)
      if started == generation { apply(mine) }
      return true
    } catch {
      failure = ToastMessage.failure(StageRecords.failureMessage(for: error))
      return false
    }
  }

  /// 수료를 본인이 남기거나 지운다(수집한 활동). 실패하면 `failure`를 채우고 false
  @discardableResult
  func setCompleted(_ completed: Bool, using session: SessionStore) async -> Bool {
    isBusy = true
    defer { isBusy = false }
    generation += 1
    let started = generation
    do {
      let mine = try await StageRecords.setCompleted(
        completed, activityID: activityID, using: session)
      if started == generation { apply(mine) }
      return true
    } catch {
      failure = ToastMessage.failure(StageRecords.failureMessage(for: error))
      return false
    }
  }

  private var path: String { "/v1/my-activities/\(activityID)" }

  /// 담기 · 바꾸기. 실패하면 `failure`를 채우고 false
  @discardableResult
  private func put(_ saveType: MySaveType, trackIDs: Set<String>, using session: SessionStore)
    async -> Bool
  {
    isBusy = true
    defer { isBusy = false }
    generation += 1
    let started = generation
    let body = SaveBody(saveType: saveType.rawValue, trackIds: trackIDs.sorted())
    do {
      let saved: MyActivity = try await session.send(
        APIRequest(method: .put, path: path, body: body))
      if started == generation { apply(saved) }
      return true
    } catch let error as APIError
      where ["TRACK_FULL", "TRACK_CHANGE_CLOSED", "TEAM_APPLICATION"].contains(error.code)
    {
      // 머리의 구분 메뉴로 신청의 트랙을 바꿀 때(서버 #277): 정원 · 모집 마감 · 팀 신청. 서버 detail에는 id가 붙어 그대로 보이지 않는다
      failure = ToastMessage.failure(ApplicationText.failure(error))
      return false
    } catch {
      failure = ToastMessage.failure(ProfileSaveFailure.message(for: error))
      return false
    }
  }

  /// 다른 길(앱 참여 신청)이 돌려준 내 기록으로 바꾼다
  func adopt(_ mine: MyActivity) {
    generation += 1
    apply(mine)
  }

  /// 기록이 지워졌다(신청 취소)
  func forget() {
    generation += 1
    record = nil
  }

  private func apply(_ mine: MyActivity) {
    record = mine
    chosen = Set(mine.trackIds)
  }

  private nonisolated struct SaveBody: Encodable, Sendable {
    let saveType: String
    let trackIds: [String]
  }
}
