import Foundation
import Observation

/// 내 활동들의 바뀐 일정 · 취소된 일정 · 보강 · 쉬는 날(내 시간표 · 홈의 오늘이 쓴다).
/// 시간표 · 오늘 응답은 취소된 회차와 쉬는 날의 회차를 빼고 주고 바뀐 회차에 표시가 없어서(서버 timetable.md), 활동마다 내 구분으로 해석한
/// 일정(회차 예외와 보강 표시가 붙어 있다)과 쉬는 날을 따로 받아 날짜로 맞춘다.
/// * 일정: 이미 가진 내 활동 응답의 해석된 일정(`resolved.schedules`)을 쓰고, 없으면 타임라인(`GET /v1/activities/{id}/timeline`, 토큰이 있으면 내 구분)
/// * 쉬는 날: `GET /v1/activities/{id}/holidays`(토큰 없이)
/// 받지 못한 활동은 표시 없이 지나간다(시간표 자체를 가리지 않게)
@Observable
final class ScheduleChangesStore {
  /// 한 활동의 재료
  struct Changes: Hashable, Sendable {
    var name: String?
    var schedules: [ActivitySchedule]
    var holidays: [ActivityHoliday]
  }

  /// 부르는 쪽이 아는 활동. `schedules`가 있으면 일정을 다시 받지 않는다
  struct Source: Sendable {
    let activityID: String
    var name: String?
    var schedules: [ActivitySchedule]?
  }

  /// 취소된 회차 하나
  struct Cancellation: Hashable, Identifiable, Sendable {
    let activityID: String
    let activityName: String?
    let schedule: ActivitySchedule
    let exception: ScheduleException

    var id: String { "\(schedule.id)-\(exception.date.isoDate)" }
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
    for source in sources where unique[source.activityID] == nil || source.schedules != nil {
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

  /// 그 칸(활동 · 일정 · 회차의 시작 날짜)을 "이 일정만" 고쳤으면 그 예외. 취소는 칸이 오지 않으므로 고친 것만 돌려준다
  func change(activityID: String, scheduleID: String?, on day: CalendarDay?) -> ScheduleException? {
    guard let scheduleID, let day,
      let schedule = byActivity[activityID]?.schedules.first(where: { $0.id == scheduleID })
    else { return nil }
    return schedule.exceptions.first { $0.date == day && !$0.cancelled }
  }

  /// 보강으로 표시한 일정의 칸인지
  func isMakeup(activityID: String, scheduleID: String?) -> Bool {
    guard let scheduleID else { return false }
    return byActivity[activityID]?.schedules.contains { $0.id == scheduleID && $0.makeup } ?? false
  }

  /// 그날 취소된 회차(활동 이름 순서는 받은 순서)
  func cancellations(on day: CalendarDay) -> [Cancellation] {
    byActivity.sorted { $0.key < $1.key }.flatMap { id, changes in
      changes.schedules.filter { $0.repeat != nil }.flatMap { schedule in
        schedule.exceptions.filter { $0.cancelled && $0.date == day }.map {
          Cancellation(
            activityID: id, activityName: changes.name, schedule: schedule, exception: $0)
        }
      }
    }
  }

  /// 그날 걸친 쉬는 날. 반복 일정이 있는 활동만(쉬는 날은 반복 일정의 회차만 뺀다)
  func holidays(on day: CalendarDay) -> [HolidayMark] {
    byActivity.sorted { $0.key < $1.key }.flatMap { id, changes in
      guard changes.schedules.contains(where: { $0.repeat != nil }) else { return [HolidayMark]() }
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
    let schedules: [ActivitySchedule]?
    if let known = source.schedules {
      schedules = known
    } else {
      schedules = await timelineSchedules(activityID: source.activityID, using: session)
    }
    let days = await holidays
    guard schedules != nil || days != nil else { return nil }
    return Changes(name: source.name, schedules: schedules ?? [], holidays: days ?? [])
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
