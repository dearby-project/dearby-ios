import Foundation
import Observation

/// 홈의 "오늘의 변경"(계약 02 "Live 카드", 웹 `TodaySection`과 같은 재료): 오늘 걸친 쉬는 날과 오늘 취소된 회차.
/// 쉬는 날은 확정된 내 활동 가운데 반복 일정이 있는 활동마다 `GET /v1/activities/{id}/holidays`로, 취소된 회차는 내 시간표의 오늘 칸
/// (`GET /v1/timetables/me?from=&to=`) 가운데 `cancelled`인 것으로 얻는다(오늘 카드에는 취소가 오지 않는다, 서버 #267).
/// 불러오는 동안과 실패했을 때는 지난 값(처음엔 빈 목록)을 그대로 둬 자리를 만들지 않는다
@Observable
final class TodayChangesStore {
  private let schedules = ScheduleChangesStore()
  private(set) var cancelled: [TimetableBlock] = []
  @ObservationIgnored private var generation = 0

  /// 오늘 걸친 쉬는 날(활동 id 순)
  var holidays: [ScheduleChangesStore.HolidayMark] { schedules.holidays(on: .today()) }

  func load(activities: [MyActivity], using session: SessionStore) async {
    guard session.userID != nil else {
      generation += 1
      cancelled = []
      schedules.reset()
      return
    }
    generation += 1
    let started = generation
    let confirmed = activities.filter {
      ($0.status == .participating || $0.status == .waiting)
        && $0.resolved.schedules.contains(where: \.isRepeating)
    }
    async let holidays: Void = schedules.load(
      confirmed.map {
        ScheduleChangesStore.Source(
          activityID: $0.activityId, name: $0.activity.name, withSchedules: false)
      }, using: session)
    let blocks = await Self.cancelledToday(using: session)
    await holidays
    guard started == generation else { return }
    if let blocks { cancelled = blocks }
  }

  /// 오늘 취소된 칸. 받지 못하면 nil
  private static func cancelledToday(using session: SessionStore) async -> [TimetableBlock]? {
    let today = CalendarDay.today().isoDate
    let request = APIRequest(
      method: .get, path: "/v1/timetables/me",
      query: [URLQueryItem(name: "from", value: today), URLQueryItem(name: "to", value: today)])
    guard let week: MyWeekTimetable = try? await session.send(request) else { return nil }
    return week.blocks.filter(\.cancelled)
  }
}
