import Foundation
import Observation

/// 활동의 회차 예외가 붙은 일정과 쉬는 날(활동 시간표의 `바뀐 일정 · 쉬는 날 보기`, 내 시간표의 쉬는 날 줄이 쓴다).
/// 내 시간표 · 오늘의 칸 자체의 바뀜 · 취소 · 보강은 서버가 칸에 싣는다(서버 timetable.md "회차 예외", #267). 쉬는 날에는 반복 회차의 칸이
/// 생기지 않으므로 그날을 그리려면 쉬는 날을 따로 받는다(서버 문서가 권하는 `GET /v1/activities/{id}/holidays`, 토큰 없이).
/// * 일정: 타임라인(`GET /v1/activities/{id}/timeline`, 토큰이 있으면 내 구분). 쉬는 날만 필요하면 받지 않는다(`withSchedules`)
/// 받지 못한 활동은 표시 없이 지나간다(시간표 자체를 가리지 않게)
@Observable
final class ScheduleChangesStore {
  /// 한 활동의 재료
  struct Changes: Hashable, Sendable {
    var name: String?
    /// 받지 않았으면 nil
    var schedules: [ActivitySchedule]?
    var holidays: [ActivityHoliday]
  }

  /// 부르는 쪽이 아는 활동. `withSchedules`가 false면 쉬는 날만 받는다
  struct Source: Sendable {
    let activityID: String
    var name: String?
    var withSchedules = true
  }

  /// 그날 걸친 쉬는 날 하나
  struct HolidayMark: Hashable, Identifiable, Sendable {
    let activityID: String
    let activityName: String?
    let holiday: ActivityHoliday

    var id: String { "\(activityID)-\(holiday.id)" }
  }

  private(set) var byActivity: [String: Changes] = [:]
  @ObservationIgnored private var generation = 0

  /// 다시 받는다. 받는 동안과 실패한 활동은 지난 값을 그대로 둔다. 한 번에 12곳까지
  func load(_ sources: [Source], using session: SessionStore) async {
    generation += 1
    let started = generation
    var unique: [String: Source] = [:]
    for source in sources where unique[source.activityID] == nil || source.withSchedules {
      var merged = source
      merged.name = source.name ?? unique[source.activityID]?.name
      unique[source.activityID] = merged
    }
    let wanted = Array(unique.values.prefix(12))
    var received: [String: Changes] = [:]
    await withTaskGroup(of: (String, Changes?).self) { group in
      for source in wanted {
        group.addTask { (source.activityID, await Self.fetch(source, using: session)) }
      }
      for await (id, changes) in group {
        if let changes { received[id] = changes }
      }
    }
    guard started == generation else { return }
    var next = byActivity.filter { unique[$0.key] != nil }
    next.merge(received) { _, new in new }
    byActivity = next
  }

  /// 로그아웃
  func reset() {
    generation += 1
    byActivity = [:]
  }

  /// 그날 걸친 쉬는 날. 일정을 받았으면 반복 일정이 있는 활동만(쉬는 날은 반복 일정의 회차만 뺀다)
  func holidays(on day: CalendarDay) -> [HolidayMark] {
    byActivity.sorted { $0.key < $1.key }.flatMap { id, changes in
      if let schedules = changes.schedules, !schedules.contains(where: { $0.repeat != nil }) {
        return [HolidayMark]()
      }
      return changes.holidays.filter { $0.contains(day) }.map {
        HolidayMark(activityID: id, activityName: changes.name, holiday: $0)
      }
    }
  }

  // MARK: 받기

  /// 활동 하나의 쉬는 날. 받지 못하면 nil(활동 상세가 쓴다)
  static func holidays(activityID: String, using session: SessionStore) async -> [ActivityHoliday]?
  {
    #if DEBUG
      if DebugFixtures.isOn { return DebugFixtures.holidays(activityID: activityID) }
    #endif
    let request = APIRequest(method: .get, path: "/v1/activities/\(activityID)/holidays")
    return try? await session.sendPublic(request, as: ActivityHolidayList.self).holidays
  }

  private static func fetch(_ source: Source, using session: SessionStore) async -> Changes? {
    async let holidays = holidays(activityID: source.activityID, using: session)
    let schedules =
      source.withSchedules
      ? await timelineSchedules(activityID: source.activityID, using: session) : nil
    let days = await holidays
    guard schedules != nil || days != nil else { return nil }
    return Changes(name: source.name, schedules: schedules, holidays: days ?? [])
  }

  /// 내 구분으로 해석한 활동 일정(타임라인). 토큰이 없거나 그 사이 로그아웃했으면 공통 일정
  private static func timelineSchedules(
    activityID: String, using session: SessionStore
  ) async -> [ActivitySchedule]? {
    #if DEBUG
      if DebugFixtures.isOn { return DebugFixtures.changeSchedules(activityID: activityID) }
    #endif
    let request = APIRequest(method: .get, path: "/v1/activities/\(activityID)/timeline")
    if session.userID != nil,
      let timeline = try? await session.send(request, as: ActivityTimeline.self)
    {
      return timeline.schedules
    }
    return try? await session.sendPublic(request, as: ActivityTimeline.self).schedules
  }
}
