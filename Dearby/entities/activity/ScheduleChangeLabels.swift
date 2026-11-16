import Foundation

/// 바뀐 일정 · 취소된 일정 · 보강 · 쉬는 날의 글(계약 02 "반복 일정"의 "달력에는 바뀐 일정으로 표시합니다", "쉬는 날과 보강").
/// 일정 카드 · 활동 시간표 · 내 시간표 · 홈의 오늘이 같은 글을 쓴다
nonisolated enum ScheduleChangeLabels {
  static let changed = "바뀐 일정"
  static let cancelled = "취소됨"
  static let makeup = "보강"
  static let holiday = "쉬는 날"

  /// 반복 일정의 앞으로의(오늘 포함) 회차 예외를 날짜 순으로. 반복이 아니면 빈 목록
  static func upcoming(_ schedule: ActivitySchedule, today: CalendarDay) -> [ScheduleException] {
    guard schedule.repeat != nil else { return [] }
    return schedule.exceptions.filter { today.days(until: $0.date) >= 0 }
      .sorted { $0.date.days(until: $1.date) > 0 }
  }

  /// 끝나지 않은(끝이 오늘이거나 뒤인) 쉬는 날, 이른 순서
  static func upcoming(_ holidays: [ActivityHoliday], today: CalendarDay) -> [ActivityHoliday] {
    holidays.filter { today.days(until: $0.to) >= 0 }.sorted { $0.from.days(until: $1.from) > 0 }
  }

  /// 그 회차의 시각 `20:00 ~ 22:00`: 바꾼 시각이 먼저, 없으면 일정의 시각. 하루 종일이면 nil
  static func timeText(_ exception: ScheduleException?, schedule: ActivitySchedule) -> String? {
    guard let start = exception?.fromTime ?? schedule.from?.time else { return nil }
    let sameDay = schedule.to.map { $0.day == schedule.from?.day } ?? true
    guard sameDay, let end = exception?.toTime ?? schedule.to?.time else { return start.text }
    return "\(start.text) ~ \(end.text)"
  }

  /// 바뀐 회차의 뒷줄: 시각 · 바꾼 장소 · 바꾼 접속 링크면 `온라인`
  static func changedDetail(_ exception: ScheduleException, schedule: ActivitySchedule) -> String {
    ActivityTimelineLabels.join([
      timeText(exception, schedule: schedule), ActivityLabels.placeLine(exception.place),
      exception.onlineUrl == nil ? nil : "온라인",
    ])
  }

  /// 쉬는 날의 날짜 글: `12월 24일 (목)` · `12월 24일 (목) ~ 12월 25일 (금)`
  static func holidayDates(_ holiday: ActivityHoliday, today: CalendarDay) -> String {
    let from = holiday.from.text(.parenthesized, today: today)
    guard holiday.to != holiday.from else { return from }
    return "\(from) ~ \(holiday.to.text(.parenthesized, today: today))"
  }

  /// 쉬는 날 한 줄: 날짜 · 이름
  static func holidayText(_ holiday: ActivityHoliday, today: CalendarDay) -> String {
    ActivityTimelineLabels.join([
      holidayDates(holiday, today: today), ActivityLabels.nonEmpty(holiday.name),
    ])
  }
}
