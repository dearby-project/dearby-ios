import Foundation
import Observation

/// 홈의 오늘 카드(`GET /v1/timetables/me/today`). 로그인했을 때만 묻고, 받지 못하면 카드가 없는 것으로 둔다(홈의 다른 묶음을 가리지 않게)
@Observable
final class TodayTimetableStore {
  private(set) var cards: [TodayTimetableCard] = []
  @ObservationIgnored private var generation = 0

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        cards =
          DebugFixtures.value("TODAY") == "none"
          ? [] : DebugFixtures.decode(DebugFixtures.todayTimetable, as: TodayTimetable.self).cards
        return
      }
    #endif
    guard let userID = session.userID else {
      cards = []
      return
    }
    let today: TodayTimetable? = try? await session.send(
      APIRequest(method: .get, path: "/v1/timetables/me/today"))
    guard started == generation, session.userID == userID else { return }
    if let today { cards = today.cards }
  }
}

/// 내 시간표의 한 주(`GET /v1/timetables/me?from=&to=`, 월요일부터 일요일까지 서울 날짜)
@Observable
final class MyWeekTimetableStore {
  enum Status: Equatable {
    case loading
    case loaded
    case failed(String)
  }

  private(set) var status: Status = .loading
  private(set) var blocks: [TimetableBlock] = []
  /// 보고 있는 주의 월요일
  private(set) var weekStart: CalendarDay
  @ObservationIgnored private var generation = 0

  init(today: CalendarDay = .today()) {
    weekStart = Self.monday(of: today)
  }

  var days: [CalendarDay] { (0..<7).compactMap { weekStart.adding(days: $0) } }

  func move(weeks: Int, using session: SessionStore) async {
    guard let next = weekStart.adding(days: weeks * 7) else { return }
    weekStart = next
    blocks = []
    status = .loading
    await load(using: session)
  }

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        blocks = DebugFixtures.decode(DebugFixtures.weekTimetable, as: MyWeekTimetable.self).blocks
        status = .loaded
        return
      }
    #endif
    guard let end = weekStart.adding(days: 6) else { return }
    do {
      let week: MyWeekTimetable = try await session.send(
        APIRequest(
          method: .get, path: "/v1/timetables/me",
          query: [
            URLQueryItem(name: "from", value: weekStart.isoDate),
            URLQueryItem(name: "to", value: end.isoDate),
          ]))
      guard started == generation else { return }
      blocks = week.blocks
      status = .loaded
    } catch {
      guard started == generation else { return }
      if blocks.isEmpty { status = .failed(LoadFailure.message(for: error, subject: "시간표")) }
    }
  }

  /// 그날에 걸친 칸(여러 날에 걸친 칸은 걸친 날마다 보인다)
  func blocks(on day: CalendarDay) -> [TimetableBlock] {
    blocks.filter { block in
      guard let from = block.from?.day else { return false }
      let to = block.to?.day ?? from
      return from.days(until: day) >= 0 && day.days(until: to) >= 0
    }
  }

  private static func monday(of day: CalendarDay) -> CalendarDay {
    // 일요일 0 ~ 토요일 6 → 월요일까지 거슬러 갈 날 수
    let weekday = CalendarDay.seoul.component(.weekday, from: day.date(at: .startOfDay)) - 1
    return day.adding(days: -((weekday + 6) % 7)) ?? day
  }
}

extension CalendarDay {
  /// 며칠 뒤(음수면 앞)의 서울 날짜
  nonisolated func adding(days: Int) -> CalendarDay? {
    guard
      let date = Self.seoul.date(byAdding: .day, value: days, to: date(at: ClockTime.startOfDay))
    else { return nil }
    return CalendarDay.today(now: date)
  }
}
