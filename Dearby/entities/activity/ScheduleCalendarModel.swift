import Foundation

/// 일정 달력(계약 02 "활동의 시간표" 프로그램 보기 · DECISIONS 2026-11-17 "구글 캘린더처럼 칸 안에 일정 막대")의 재료.
/// 한 막대는 한 일정(회차)이고 여러 날이면 시작일부터 끝일까지 이어진다. 종류별 색: 일정(청록) · 바뀐 일정 · 보강(호박) · 취소(빨강 + 취소선) · 과제 마감(짙은 색).
/// 쉬는 날은 막대가 아니라 칸 바탕이다. 반복 일정의 회차는 서버가 오늘부터 92일 안만 주므로(`occurrences`) 그 밖의 날은 매일 · 매주(간격 1) 규칙을 앱이 펼쳐 채우고,
/// 그 밖의 반복(매월 · 매년 · 간격이 큰 매주)은 서버가 준 회차만 보인다
nonisolated enum ScheduleCalendar {
  enum Kind: Hashable, Sendable {
    case schedule, changed, cancelled, deadline
  }

  struct Bar: Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let kind: Kind
    let from: CalendarDay
    let to: CalendarDay
    /// 그날 목록의 두 번째 줄(시각 · 장소)
    var detail: String?
    /// 누르면 여는 일정 상세(취소한 회차 · 과제 마감은 없다)
    var stop: ScheduleStop?

    func covers(_ day: CalendarDay) -> Bool {
      from.days(until: day) >= 0 && day.days(until: to) >= 0
    }
  }

  /// 달력에 올릴 막대를 시작일 순으로(같으면 긴 것이 먼저).
  /// `showsPlace`(일정마다 장소가 다른 활동)이면 그날 목록의 뒷줄에 그 회차의 장소(물려받은 것 포함)를 붙인다
  static func bars(
    schedules: [ActivitySchedule], assignments: [ActivityAssignment], holidays: [ActivityHoliday],
    today: CalendarDay = .today(), activityPlace: ActivityPlace? = nil, showsPlace: Bool = false
  ) -> [Bar] {
    var result: [Bar] = []
    func detail(_ time: String?, _ stop: ScheduleStop) -> String? {
      ActivityTimelineLabels.join([time] + (showsPlace ? SchedulePlaces.lineParts(stop) : []))
        .nilIfEmpty
    }
    for schedule in schedules {
      guard let first = schedule.from else { continue }
      guard let rule = schedule.repeat else {
        let end = schedule.to?.day ?? first.day
        let stop = SchedulePlaces.stop(schedule, activityPlace: activityPlace, today: today)
        result.append(
          Bar(
            id: schedule.id, title: schedule.title,
            kind: schedule.makeup ? .changed : .schedule, from: first.day,
            to: first.day.days(until: end) < 0 ? first.day : end,
            detail: detail(ScheduleChangeLabels.timeText(nil, schedule: schedule), stop),
            stop: stop))
        continue
      }
      let cancelled = Set(schedule.exceptions.filter(\.cancelled).map(\.date))
      var covered: Set<CalendarDay> = []
      for occurrence in schedule.occurrences ?? [] {
        covered.insert(occurrence.from.day)
        guard !cancelled.contains(occurrence.from.day) else { continue }
        let end = occurrence.to?.day ?? occurrence.from.day
        let stop = SchedulePlaces.stop(
          schedule, occurrence: occurrence, activityPlace: activityPlace, today: today)
        result.append(
          Bar(
            id: "\(schedule.id)-\(occurrence.from.day.isoDate)",
            title: ActivityLabels.nonEmpty(occurrence.title) ?? schedule.title,
            kind: occurrence.changed ? .changed : .schedule, from: occurrence.from.day,
            to: occurrence.from.day.days(until: end) < 0 ? occurrence.from.day : end,
            detail: detail(
              occurrence.from.time.map { start in
                occurrence.to?.time.map { "\(start.text) ~ \($0.text)" } ?? start.text
              }, stop),
            stop: stop))
      }
      for exception in schedule.exceptions {
        covered.insert(exception.date)
        let stop =
          exception.cancelled
          ? nil
          : SchedulePlaces.stop(
            schedule, exception: exception, activityPlace: activityPlace, today: today)
        result.append(
          Bar(
            id: "\(schedule.id)-x-\(exception.date.isoDate)",
            title: ActivityLabels.nonEmpty(exception.title) ?? schedule.title,
            kind: exception.cancelled ? .cancelled : .changed, from: exception.date,
            to: exception.date,
            detail: stop.flatMap { stop in
              showsPlace
                ? detail(ScheduleChangeLabels.timeText(exception, schedule: schedule), stop)
                : ScheduleChangeLabels.changedDetail(exception, schedule: schedule)
            },
            stop: stop))
      }
      // 서버 회차 밖의 날(지난 날 · 92일 뒤)은 매일 · 매주 규칙을 펼쳐 채운다
      let window = Window(from: today, to: today.adding(days: 92) ?? today)
      for day in expand(rule, from: first.day)
      where !covered.contains(day) && !window.contains(day)
        && !holidays.contains(where: { $0.contains(day) })
      {
        let stop = SchedulePlaces.stop(
          schedule, day: day, activityPlace: activityPlace, today: today)
        result.append(
          Bar(
            id: "\(schedule.id)-\(day.isoDate)", title: schedule.title, kind: .schedule, from: day,
            to: day,
            detail: detail(ScheduleChangeLabels.timeText(nil, schedule: schedule), stop),
            stop: stop))
      }
    }
    // 과제 마감: 같은 날은 한 막대로 묶는다
    let byDay = Dictionary(grouping: assignments, by: { $0.dueAt.day })
    for (day, items) in byDay {
      result.append(
        Bar(
          id: "due-\(day.isoDate)",
          title: items.count == 1 ? "\(items[0].title) 마감" : "과제 \(items.count)개 마감",
          kind: .deadline, from: day, to: day, detail: items.map(\.title).joined(separator: " · ")))
    }
    return result.sorted {
      let gap = $0.from.days(until: $1.from)
      if gap != 0 { return gap > 0 }
      let lhs = $0.from.days(until: $0.to)
      let rhs = $1.from.days(until: $1.to)
      return lhs != rhs ? lhs > rhs : $0.id < $1.id
    }
  }

  struct Window {
    let from: CalendarDay
    let to: CalendarDay
    func contains(_ day: CalendarDay) -> Bool {
      from.days(until: day) >= 0 && day.days(until: to) >= 0
    }
  }

  /// 매일 · 매주(간격 1)를 날짜로 펼친다. 시작 뒤 400일까지. 건너뛸 날은 뺀다(회차 수는 빼기 전에 센다)
  static func expand(_ rule: ScheduleRepeat, from start: CalendarDay) -> [CalendarDay] {
    guard rule.frequency == .daily || (rule.frequency == .weekly && rule.interval == 1) else {
      return []
    }
    let weekdays: Set<Int> =
      rule.frequency == .weekly
      ? Set(rule.weekdays.isEmpty ? [start.weekdayIndex] : rule.weekdays.map(weekdayIndex)) : []
    var days: [CalendarDay] = []
    var counted = 0
    for offset in 0...400 {
      guard let day = start.adding(days: offset) else { break }
      if let until = rule.until, day.days(until: until) < 0 { break }
      if rule.frequency == .daily {
        guard offset % max(rule.interval, 1) == 0 else { continue }
      } else if !weekdays.contains(day.weekdayIndex) {
        continue
      }
      counted += 1
      if let count = rule.count, counted > count { break }
      if rule.skipDates.contains(day) { continue }
      days.append(day)
    }
    return days
  }

  private static func weekdayIndex(_ weekday: ScheduleWeekday) -> Int {
    switch weekday {
    case .sunday: 0
    case .monday: 1
    case .tuesday: 2
    case .wednesday: 3
    case .thursday: 4
    case .friday: 5
    case .saturday: 6
    }
  }

  // MARK: 달 칸

  /// 한 달의 주(일요일부터). 앞뒤 달의 날도 채워 7일씩 묶는다
  static func weeks(of year: Int, month: Int) -> [[CalendarDay]] {
    guard let first = CalendarDay(year: year, month: month, day: 1),
      let start = first.adding(days: -first.weekdayIndex)
    else { return [] }
    var weeks: [[CalendarDay]] = []
    var cursor = start
    while weeks.count < 6 {
      var week: [CalendarDay] = []
      for _ in 0..<7 {
        week.append(cursor)
        cursor = cursor.adding(days: 1) ?? cursor
      }
      weeks.append(week)
      if cursor.month != month { break }
    }
    return weeks
  }

  /// 한 주에 걸치는 막대의 조각: 칸 `column..<column+length`, 줄 `lane`
  struct Segment: Hashable, Identifiable {
    let bar: Bar
    let column: Int
    let length: Int
    let lane: Int
    let continuesBefore: Bool
    let continuesAfter: Bool
    var id: String { "\(bar.id)#\(column)" }
  }

  /// 한 주의 조각들(겹치지 않게 위 줄부터 채움)
  static func segments(in week: [CalendarDay], bars: [Bar]) -> [Segment] {
    guard let first = week.first, let last = week.last else { return [] }
    var laneEnds: [Int] = []
    var result: [Segment] = []
    for bar in bars {
      guard first.days(until: bar.to) >= 0, bar.from.days(until: last) >= 0 else { continue }
      let startColumn = max(0, first.days(until: bar.from))
      let endColumn = min(6, first.days(until: bar.to))
      var lane = 0
      while lane < laneEnds.count, laneEnds[lane] >= startColumn { lane += 1 }
      if lane == laneEnds.count { laneEnds.append(endColumn) } else { laneEnds[lane] = endColumn }
      result.append(
        Segment(
          bar: bar, column: startColumn, length: endColumn - startColumn + 1, lane: lane,
          continuesBefore: first.days(until: bar.from) < 0,
          continuesAfter: bar.to.days(until: last) < 0))
    }
    return result
  }
}

extension String {
  nonisolated fileprivate var nilIfEmpty: String? { isEmpty ? nil : self }
}
