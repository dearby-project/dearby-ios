import Foundation

/// "내 캘린더와 겹치는지 보기"의 비교 규칙(계약 02 "내 캘린더와 겹치는지 보기", DECISIONS 2026-11-16 "겹침 확인" · "바쁨/한가함").
/// 화면 · EventKit과 떨어진 순수 함수다. 같은 규칙을 Android도 만들므로 규칙을 여기에 모아 적는다.
///
/// 비교하는 쪽(회차, `Slot`): 활동의 일정 카드가 받는 것(`GET /v1/activities/{id}/timeline`의 `schedules` · `period`, `holidays`)을 그대로 쓴다.
/// 타임라인은 이미 내 구분으로 해석한 것이라 속한 트랙이 있는 참가자는 공통 일정과 자기 트랙의 일정만 온다(선발 일정 `SELECTION`은 오지 않는다).
/// * 프로그램(`program.mode != EVENT`): 일정(회차)마다 하나이고 **아직 지나지 않은 것**(`end > now`)만 센다. 반복 일정은 서버가 준 회차(`occurrences`, 오늘부터 92일 안)에
///   "이 일정만" 고친 회차(`exceptions`)를 더하고, 그 밖의 날은 매일 · 매주(간격 1) 규칙을 펼쳐 채운다(일정 달력 `ScheduleCalendar`와 같다). 취소한 회차 · 쉬는 날 · 건너뛸 날은 뺀다.
///   날짜가 글자뿐인 일정(`from` 없음)은 비교하지 않는다. 시간표 항목은 비교하지 않는다.
/// * 이벤트(`mode == EVENT`): 전체 시간 전체를 비교한다(지난 것도 뺀 것 없이). 활동 일정이 하나도 없으면 활동 기간(`period`) 하나가 전체 시간이다.
/// * 한 회차의 구간(`span`, 서울 시각): 시작과 끝에 시각이 모두 있으면 `[시작, 끝)`. 끝이 있는데 어느 한쪽 시각이 없으면 종일로 보아 `[시작 날 00:00, 끝 날 다음 날 00:00)`.
///   끝이 없으면 시각이 있을 때 그 순간 하나(`[t, t)`), 시각도 없으면 그날 하루. 끝이 시작보다 이르면 시작과 같게 본다.
///
/// 비교되는 쪽(기기 캘린더 일정, `Personal`): 아래는 겹침으로 세지 않는다.
/// * 종일 일정 · 취소된 일정 · 내가 거절한 일정(참석자 중 나의 상태가 declined) · "한가함"(availability free)으로 표시한 일정
/// * Dearby에서 내보낸 같은 활동의 항목(`isFromActivity`): 서버 ics(구독 주소 · 파일로 받기)가 넣는 값으로 가린다.
///   `URL`은 `{웹}/activities/{활동 id}`, `UID`는 `schedule-{일정 id}@dearby.wid.io.kr` · `activity-{활동 id}@…` · `recruitment-end-{활동 id}@…` ·
///   `assignment-due-{활동 id}-{yyyyMMddTHHmm}@…`다(dearby-server `domain/calendar/CalendarEntries`). 기기에서 읽은 URL · 메모(구글 캘린더는 URL을 설명에 넣는다) ·
///   외부 식별자(EventKit `calendarItemExternalIdentifier`)에서 같은 활동 id를 가리키면 뺀다. 다른 활동의 항목은 센다.
///
/// 겹침 판정: 구간 `[s1, e1)`과 `[s2, e2)`는 `s1 < e2 && s2 < e1`이면 겹친다. 끝과 시작이 같으면(14:00에 끝나고 14:00에 시작) 겹치지 않는다(Android와 같은 식).
/// 결과: 비교한 회차 수(`total`), 겹친 회차(`matches`)와 그 회차마다 겹친 개인 일정, 겹치는 날짜(겹친 회차의 시작 날, 서울)
nonisolated enum CalendarOverlap {
  /// Dearby가 ics에 적는 UID의 도메인(서버 `CalendarEntries.UID_DOMAIN`)
  static let uidDomain = "dearby.wid.io.kr"

  /// 비교에 쓰는 활동의 재료. 활동의 일정 카드가 이미 받은 것이라 다시 받지 않는다
  struct Input: Sendable {
    let activityID: String
    /// 이벤트(전체 시간을 비교)인지, 프로그램(지나지 않은 회차를 비교)인지
    let isEvent: Bool
    let schedules: [ActivitySchedule]
    let period: ActivityRange?
    let holidays: [ActivityHoliday]
    /// 갈리는 구분을 고르지 않아 서버가 날짜를 주지 않았다(트랙을 먼저 골라야 한다)
    let datesHidden: Bool
  }

  /// 비교하는 회차 하나
  struct Slot: Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
  }

  /// 기기 캘린더의 일정 하나(EventKit에서 읽은 값만 옮긴 것)
  struct Personal: Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let isCancelled: Bool
    /// 내가 거절한 일정
    let isDeclined: Bool
    /// "한가함"으로 표시한 일정
    let isFree: Bool
    let url: String?
    let notes: String?
    let externalID: String?
  }

  struct Match: Hashable, Identifiable, Sendable {
    let slot: Slot
    let events: [Personal]
    var id: String { slot.id }
  }

  struct Report: Hashable, Sendable {
    /// 비교한 회차 수
    let total: Int
    /// 겹친 회차(시작 순)
    let matches: [Match]
    /// 겹치는 날짜(겹친 회차의 시작 날, 중복 없이 이른 순)
    let days: [CalendarDay]
  }

  // MARK: 비교하는 회차

  /// 비교할 회차를 시작 순으로. 프로그램은 `now`까지 끝난 것을 뺀다
  static func slots(
    _ input: Input, now: Date = .now, today: CalendarDay = .today()
  ) -> [Slot] {
    var result: [Slot] = []
    let activitySchedules = input.schedules.filter { $0.phase == .activity }
    for schedule in activitySchedules {
      guard let first = schedule.from else { continue }
      let spanDays = max(first.day.days(until: schedule.to?.day ?? first.day), 0)
      func slot(on day: CalendarDay, fromTime: ClockTime?, toTime: ClockTime?, title: String)
        -> Slot
      {
        let endDay = schedule.to == nil ? nil : (day.adding(days: spanDays) ?? day)
        return makeSlot(
          id: "\(schedule.id)-\(day.isoDate)", title: title, from: (day, fromTime),
          to: endDay.map { ($0, toTime) })
      }
      guard let rule = schedule.repeat else {
        result.append(
          makeSlot(
            id: schedule.id, title: schedule.title, from: (first.day, first.time),
            to: schedule.to.map { ($0.day, $0.time) }))
        continue
      }
      let cancelled = Set(schedule.exceptions.filter(\.cancelled).map(\.date))
      var covered: Set<CalendarDay> = []
      for occurrence in schedule.occurrences ?? [] {
        covered.insert(occurrence.from.day)
        guard !cancelled.contains(occurrence.from.day) else { continue }
        result.append(
          makeSlot(
            id: "\(schedule.id)-\(occurrence.from.day.isoDate)",
            title: ActivityLabels.nonEmpty(occurrence.title) ?? schedule.title,
            from: (occurrence.from.day, occurrence.from.time),
            to: occurrence.to.map { ($0.day, $0.time) }))
      }
      // "이 일정만" 고친 회차가 서버 회차 밖(92일 뒤)에 있으면 여기서 더한다
      for exception in schedule.exceptions {
        let isListed = covered.contains(exception.date)
        covered.insert(exception.date)
        guard !exception.cancelled, !isListed else { continue }
        result.append(
          slot(
            on: exception.date, fromTime: exception.fromTime ?? first.time,
            toTime: exception.toTime ?? schedule.to?.time,
            title: ActivityLabels.nonEmpty(exception.title) ?? schedule.title))
      }
      // 서버 회차 밖의 날(지난 날 · 92일 뒤)은 매일 · 매주 규칙을 펼쳐 채운다
      let window = ScheduleCalendar.Window(from: today, to: today.adding(days: 92) ?? today)
      for day in ScheduleCalendar.expand(rule, from: first.day)
      where !covered.contains(day) && !window.contains(day)
        && !input.holidays.contains(where: { $0.contains(day) })
      {
        result.append(
          slot(on: day, fromTime: first.time, toTime: schedule.to?.time, title: schedule.title))
      }
    }
    // 일정이 하나도 없는 이벤트는 활동 기간이 전체 시간이다
    if activitySchedules.isEmpty, input.isEvent, let from = input.period?.from {
      result.append(
        makeSlot(
          id: "period", title: "활동 시간", from: (from.day, from.time),
          to: input.period?.to.map { ($0.day, $0.time) }))
    }
    if !input.isEvent { result.removeAll { $0.end <= now } }
    return result.sorted { ($0.start, $0.id) < ($1.start, $1.id) }
  }

  /// 한 회차의 구간. 위 "한 회차의 구간" 규칙
  static func makeSlot(
    id: String, title: String, from: (day: CalendarDay, time: ClockTime?),
    to: (day: CalendarDay, time: ClockTime?)?
  ) -> Slot {
    let startOfFrom = from.day.date(at: .startOfDay)
    func nextMidnight(_ day: CalendarDay) -> Date {
      (day.adding(days: 1) ?? day).date(at: .startOfDay)
    }
    guard let to else {
      guard let time = from.time else {
        return Slot(
          id: id, title: title, start: startOfFrom, end: nextMidnight(from.day), isAllDay: true)
      }
      let point = from.day.date(at: time)
      return Slot(id: id, title: title, start: point, end: point, isAllDay: false)
    }
    if let fromTime = from.time, let toTime = to.time {
      let start = from.day.date(at: fromTime)
      return Slot(
        id: id, title: title, start: start, end: max(to.day.date(at: toTime), start),
        isAllDay: false)
    }
    return Slot(
      id: id, title: title, start: startOfFrom,
      end: max(nextMidnight(to.day), nextMidnight(from.day)), isAllDay: true)
  }

  // MARK: 비교

  /// 구간 `[s1, e1)`과 `[s2, e2)`가 겹치는지(끝과 시작이 같으면 겹치지 않는다)
  static func overlaps(_ s1: Date, _ e1: Date, _ s2: Date, _ e2: Date) -> Bool {
    s1 < e2 && s2 < e1
  }

  /// 기기 일정이 겹침으로 셀 수 있는 종류인지(종일 · 취소 · 거절 · 한가함 · 같은 활동의 Dearby 항목이 아니다)
  static func counts(_ event: Personal, in input: Input) -> Bool {
    !event.isAllDay && !event.isCancelled && !event.isDeclined && !event.isFree
      && !isFromActivity(event, input: input)
  }

  /// 같은 활동을 가리키는 Dearby ics 항목인지. 활동 페이지 주소는 `URL` · 메모에서, UID는 외부 식별자에서 본다
  static func isFromActivity(_ event: Personal, input: Input) -> Bool {
    let id = input.activityID.lowercased()
    for text in [event.url, event.notes] {
      if let text, pointsToActivity(text.lowercased(), id: id) { return true }
    }
    guard let uid = event.externalID?.lowercased(), uid.contains("@\(uidDomain)") else {
      return false
    }
    if ["activity-\(id)@", "recruitment-end-\(id)@", "assignment-due-\(id)-"].contains(where: {
      uid.contains($0)
    }) {
      return true
    }
    return input.schedules.contains { uid.contains("schedule-\($0.id.lowercased())@") }
  }

  /// `…/activities/{id}` 뒤에 id가 이어지지 않는 곳이 있는지(다른 id의 앞부분과 헷갈리지 않게)
  private static func pointsToActivity(_ text: String, id: String) -> Bool {
    let needle = "/activities/\(id)"
    var searchRange = text.startIndex..<text.endIndex
    while let found = text.range(of: needle, range: searchRange) {
      if found.upperBound == text.endIndex { return true }
      let next = text[found.upperBound]
      if !(next.isLetter || next.isNumber || next == "-") { return true }
      searchRange = found.upperBound..<text.endIndex
    }
    return false
  }

  /// 회차마다 겹친 개인 일정을 찾는다
  static func report(slots: [Slot], events: [Personal], input: Input) -> Report {
    let counted = events.filter { counts($0, in: input) }.sorted { $0.start < $1.start }
    var matches: [Match] = []
    for slot in slots {
      let hits = counted.filter { overlaps(slot.start, slot.end, $0.start, $0.end) }
      if !hits.isEmpty { matches.append(Match(slot: slot, events: hits)) }
    }
    var days: [CalendarDay] = []
    for match in matches {
      let day = CalendarDay.today(now: match.slot.start)
      if !days.contains(day) { days.append(day) }
    }
    return Report(total: slots.count, matches: matches, days: days)
  }
}
