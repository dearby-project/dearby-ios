import Foundation
import Observation

/// 홈의 오늘 카드와 잠금 화면의 진행 중 표시(`GET /v1/timetables/me/today`). 앱에 하나이고 홈 · 앱(포그라운드)이 함께 부른다.
/// 로그인했을 때만 묻고, 받지 못하면 보이던 카드를 그대로 둔다(홈의 다른 묶음을 가리지 않게)
@Observable
final class TodayTimetableStore {
  private(set) var cards: [TodayTimetableCard] = []
  /// 카드가 누구의 오늘인지(로그아웃이면 `id`가 nil: "카드 없음"을 안 것이다). 아직 받지 못했으면 nil
  private(set) var loadedFor: Owner?
  @ObservationIgnored private var generation = 0
  /// 같은 사용자의 요청이 이미 가고 있으면 새로 보내지 않고 그 결과를 기다린다(앱 시작에 홈과 앱이 함께 부를 때)
  @ObservationIgnored private var inFlight: (userID: String?, task: Task<Void, Never>)?

  func load(using session: SessionStore) async {
    if let inFlight, inFlight.userID == session.userID {
      await inFlight.task.value
      return
    }
    let task = Task { await fetch(using: session) }
    inFlight = (session.userID, task)
    await task.value
    if inFlight?.task == task { inFlight = nil }
  }

  private func fetch(using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        if let phase = DebugFixtures.value("LIVE") {
          // 지금 시각 기준의 오늘(시작 전 · 진행 중 · 끝남): 라이브 액티비티를 시뮬레이터에서 띄워 볼 때
          cards =
            DebugFixtures.decode(DebugFixtures.liveToday(phase), as: TodayTimetable.self).cards
        } else {
          cards =
            DebugFixtures.value("TODAY") == "none"
            ? [] : DebugFixtures.decode(DebugFixtures.todayTimetable, as: TodayTimetable.self).cards
        }
        loadedFor = Owner(id: session.userID)
        return
      }
    #endif
    guard let userID = session.userID else {
      cards = []
      loadedFor = Owner(id: nil)
      return
    }
    let today: TodayTimetable? = try? await session.send(
      APIRequest(method: .get, path: "/v1/timetables/me/today"))
    guard started == generation, session.userID == userID else { return }
    if let today {
      cards = today.cards
      loadedFor = Owner(id: userID)
    }
  }

  /// 이 사용자의 오늘을 받았는지. 라이브 액티비티는 받기 전에는 고치지 않는다
  /// (앱 시작에 요청이 실패했다고, 계정이 바뀐 사이에 앞 사람의 카드로 떠 있던 표시를 바꾸지 않게)
  func isLoaded(for userID: String?) -> Bool {
    loadedFor == Owner(id: userID)
  }

  struct Owner: Equatable {
    let id: String?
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
