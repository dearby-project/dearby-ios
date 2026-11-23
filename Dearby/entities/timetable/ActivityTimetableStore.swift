import Foundation
import Observation

/// 활동 하나의 시간표(서버 timetable.md): "전체"(`GET /v1/activities/{id}/timetable`), 격자의 가로가 되는 활동의 구분
/// (`GET /v1/activities/{id}`), 확정된 참가자면 "내 일정"(`…/timetable/mine`). 담기 · 빼기(`PUT · DELETE /v1/timetable-picks/{itemId}`)도 여기서 한다
@Observable
final class ActivityTimetableStore {
  enum Status: Equatable {
    case loading
    case loaded
    case notFound
    case failed(String)
  }

  let activityID: String
  private(set) var status: Status = .loading
  private(set) var timetable: ActivityTimetable?
  private(set) var activity: TimetableActivity?
  private(set) var mine: MyActivityTimetable?
  /// 담기 · 빼기를 보내는 항목
  private(set) var busyItemID: String?
  @ObservationIgnored private var generation = 0

  init(activityID: String) {
    self.activityID = activityID
  }

  var hasItems: Bool { timetable?.sections.contains { !$0.items.isEmpty } ?? false }

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        // 가짜 컨퍼런스 하나에만 시간표가 있다(바뀐 일정 화면은 부트캠프에 같은 시간표를 빌려 쓴다)
        let borrows =
          activityID == DebugFixtures.bootcampActivityID
          && DebugFixtures.value("SCREEN") == "timetableChanges"
        guard activityID == DebugFixtures.timetableActivityID || borrows else {
          status = .loaded
          return
        }
        timetable = DebugFixtures.decode(DebugFixtures.timetable, as: ActivityTimetable.self)
        activity = DebugFixtures.decode(DebugFixtures.timetableActivity, as: TimetableActivity.self)
        mine = DebugFixtures.decode(DebugFixtures.timetableMine, as: MyActivityTimetable.self)
        status = .loaded
        return
      }
    #endif
    let id = activityID
    let signedIn = session.userID != nil
    async let table: Result<ActivityTimetable, any Error> = Self.result {
      let request = APIRequest(method: .get, path: "/v1/activities/\(id)/timetable")
      if signedIn, let mine = try? await session.send(request, as: ActivityTimetable.self) {
        return mine
      }
      return try await session.sendPublic(request, as: ActivityTimetable.self)
    }
    async let head: Result<TimetableActivity, any Error> = Self.result {
      try await session.sendPublic(
        APIRequest(method: .get, path: "/v1/activities/\(id)"), as: TimetableActivity.self)
    }
    let (tableResult, headResult) = await (table, head)
    guard started == generation else { return }
    switch tableResult {
    case .success(let value):
      timetable = value
      activity = try? headResult.get()
      if value.participant {
        mine = try? await session.send(
          APIRequest(method: .get, path: "/v1/activities/\(id)/timetable/mine"))
      } else {
        mine = nil
      }
      guard started == generation else { return }
      status = .loaded
    case .failure(let error):
      if LoadFailure.isNotFound(error) {
        status = .notFound
      } else if timetable == nil {
        status = .failed(LoadFailure.message(for: error, subject: "시간표"))
      }
    }
  }

  /// 담기의 결과: 겹치는 공통 · 내 트랙 항목이 있는지(`overlaps`)와, 같은 시간대여서 서버가 대신 뺀 내가 담은 항목(`replacedIDs`, 그 제목은 `replacedTitles`)
  struct PickOutcome {
    var overlaps = false
    var replacedIDs: [String] = []
    var replacedTitles: [String] = []
  }

  /// 담거나 뺀다. 담으면 같은 전체 시간에서 시간이 겹치던 내가 담은 항목은 서버가 대신 빼고(`replacedItemIds`), 그 항목은 화면에서도 끈다.
  /// 실패하면 던지고 화면은 그대로다
  func setPicked(_ picked: Bool, itemID: String, using session: SessionStore) async throws
    -> PickOutcome
  {
    busyItemID = itemID
    defer { busyItemID = nil }
    var outcome = PickOutcome()
    #if DEBUG
      if DebugFixtures.isOn {
        // 가짜 응답: 서버처럼 겹치던 담은 항목을 대신 뺀다
        if picked { outcome.replacedIDs = replacedByPicking(itemID).map(\.id) }
      } else {
        (outcome.overlaps, outcome.replacedIDs) = try await send(
          picked, itemID: itemID, using: session)
      }
    #else
      (outcome.overlaps, outcome.replacedIDs) = try await send(
        picked, itemID: itemID, using: session)
    #endif
    outcome.replacedTitles = outcome.replacedIDs.compactMap { item(id: $0)?.title }
    apply(picked, itemID: itemID, replacedIDs: outcome.replacedIDs)
    await refresh(using: session)
    return outcome
  }

  /// `되돌리기`: 새로 담은 항목을 빼고 대신 빠졌던 항목을 다시 담는다(서버가 한 번에 한다). 실패하면 던진다.
  /// 어느 쪽이든 서버의 값으로 다시 받는다
  func undoReplace(
    newItemID: String, restoring restoredIDs: [String], using session: SessionStore
  ) async throws {
    busyItemID = newItemID
    defer { busyItemID = nil }
    do {
      #if DEBUG
        if !DebugFixtures.isOn {
          try await sendUndo(newItemID: newItemID, restoring: restoredIDs, using: session)
        }
      #else
        try await sendUndo(newItemID: newItemID, restoring: restoredIDs, using: session)
      #endif
    } catch {
      await refresh(using: session)
      throw error
    }
    apply(false, itemID: newItemID, restoringIDs: restoredIDs)
    await refresh(using: session)
  }

  /// 시간표 · 내 일정을 다시 받는다(담은 수와 내 일정이 바뀌므로)
  private func refresh(using session: SessionStore) async {
    guard timetable?.participant == true, session.userID != nil else { return }
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    await load(using: session)
  }

  private func send(_ picked: Bool, itemID: String, using session: SessionStore) async throws
    -> (overlaps: Bool, replacedIDs: [String])
  {
    let path = "/v1/timetable-picks/\(itemID)"
    if picked {
      let result: TimetablePickResult = try await session.send(
        APIRequest(method: .put, path: path))
      return (!result.overlapItemIds.isEmpty, result.replacedItemIds)
    }
    try await session.send(APIRequest(method: .delete, path: path))
    return (false, [])
  }

  /// `DELETE /v1/timetable-picks/{새 항목}?restore={id},{id}`
  private func sendUndo(
    newItemID: String, restoring restoredIDs: [String], using session: SessionStore
  ) async throws {
    try await session.send(
      APIRequest(
        method: .delete, path: "/v1/timetable-picks/\(newItemID)",
        query: [URLQueryItem(name: "restore", value: restoredIDs.joined(separator: ","))]))
  }

  func item(id: String) -> TimetableItem? {
    timetable?.sections.lazy.flatMap(\.items).first { $0.id == id }
  }

  /// `itemID`를 담으면 서버가 대신 뺄 항목(가짜 응답용): 같은 전체 시간에서 내가 담은 골라 담기 항목 가운데 시간이 (일부라도) 겹치는 것.
  /// 겹침은 [시작, 끝)이라 끝과 시작이 같으면 겹치지 않는다
  private func replacedByPicking(_ itemID: String) -> [TimetableItem] {
    guard let section = timetable?.sections.first(where: { $0.items.contains { $0.id == itemID } }),
      let target = section.items.first(where: { $0.id == itemID })
    else { return [] }
    return section.items.filter {
      $0.id != itemID && $0.kind == "ITEM" && $0.pickable && $0.picked
        && $0.start.minutes < target.end.minutes && target.start.minutes < $0.end.minutes
    }
  }

  /// 화면의 표시를 서버의 답에 맞춘다. 담으면 `replacedIDs`는 끄고, 되돌리면 `restoringIDs`를 켠다
  private func apply(
    _ picked: Bool, itemID: String, replacedIDs: [String] = [], restoringIDs: [String] = []
  ) {
    guard var table = timetable else { return }
    for sectionIndex in table.sections.indices {
      for itemIndex in table.sections[sectionIndex].items.indices {
        let id = table.sections[sectionIndex].items[itemIndex].id
        if id == itemID {
          table.sections[sectionIndex].items[itemIndex].picked = picked
        } else if replacedIDs.contains(id) {
          table.sections[sectionIndex].items[itemIndex].picked = false
        } else if restoringIDs.contains(id) {
          table.sections[sectionIndex].items[itemIndex].picked = true
        }
      }
    }
    timetable = table
  }

  private static func result<Value: Sendable>(
    _ body: @escaping @Sendable () async throws -> Value
  ) async -> Result<Value, any Error> {
    // 기다리는 화면과 따로 띄워 화면을 떠나도 끝까지 받는다
    await Task {
      do { return .success(try await body()) } catch { return .failure(error) }
    }.value
  }

  /// 담기 · 빼기가 실패했을 때의 글
  static func pickFailureMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.code == "NOT_PARTICIPANT": "참여가 확정된 사람만 담을 수 있어요"
    case let error as APIError where error.code == "TIMETABLE_ITEM_NOT_FOUND": "없어진 항목이에요"
    default: "담지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }
}
