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

  /// 담거나 뺀다. 담았는데 내 다른 항목과 시간이 겹치면 true(화면이 "겹쳐요"를 알린다). 실패하면 던진다
  func setPicked(_ picked: Bool, itemID: String, using session: SessionStore) async throws -> Bool {
    busyItemID = itemID
    defer { busyItemID = nil }
    var overlaps = false
    #if DEBUG
      if !DebugFixtures.isOn {
        overlaps = try await send(picked, itemID: itemID, using: session)
      }
    #else
      overlaps = try await send(picked, itemID: itemID, using: session)
    #endif
    apply(picked, itemID: itemID)
    if timetable?.participant == true, session.userID != nil {
      #if DEBUG
        if DebugFixtures.isOn { return overlaps }
      #endif
      mine = try? await session.send(
        APIRequest(method: .get, path: "/v1/activities/\(activityID)/timetable/mine"))
    }
    return overlaps
  }

  private func send(_ picked: Bool, itemID: String, using session: SessionStore) async throws
    -> Bool
  {
    let path = "/v1/timetable-picks/\(itemID)"
    if picked {
      let result: TimetablePickResult = try await session.send(
        APIRequest(method: .put, path: path))
      return !result.overlapItemIds.isEmpty
    }
    try await session.send(APIRequest(method: .delete, path: path))
    return false
  }

  private func apply(_ picked: Bool, itemID: String) {
    guard var table = timetable else { return }
    for sectionIndex in table.sections.indices {
      for itemIndex in table.sections[sectionIndex].items.indices
      where table.sections[sectionIndex].items[itemIndex].id == itemID {
        table.sections[sectionIndex].items[itemIndex].picked = picked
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
