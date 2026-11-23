import Foundation

/// 겹침 결과의 글(계약 02 "내 캘린더와 겹치는지 보기"). 시각은 앱의 다른 곳처럼 서울 시각으로 쓴다
nonisolated enum CalendarOverlapLabels {
  static let buttonTitle = "내 캘린더와 겹치는지 보기"
  static let privacyNote = "기기 안에서만 비교하고 서버로 보내거나 저장하지 않아요. 겹쳐도 지원하고 담을 수 있어요."

  /// 결과 머리글: `일정 120개 중 3개가 겹쳐요` · `겹치는 일정이 없어요` · `비교할 일정이 없어요`
  static func headline(_ report: CalendarOverlap.Report) -> String {
    if report.total == 0 { return "비교할 일정이 없어요" }
    if report.matches.isEmpty { return "겹치는 일정이 없어요" }
    return "일정 \(report.total)개 중 \(report.matches.count)개가 겹쳐요"
  }

  /// 머리글 아래 보조 글
  static func subline(_ report: CalendarOverlap.Report) -> String? {
    if report.total == 0 { return "아직 지나지 않은 일정이 없거나 날짜가 정해지지 않았어요." }
    if report.matches.isEmpty { return "일정 \(report.total)개를 내 캘린더와 비교했어요." }
    return nil
  }

  /// 날짜 소제목: `11월 9일 (월)`
  static func dayHeading(_ day: CalendarDay, today: CalendarDay) -> String {
    day.text(.parenthesized, today: today)
  }

  /// 회차의 시각 글. 종일이면 `종일`, 하루 안이면 `14:00 ~ 16:00`, 순간이면 `14:00`, 날을 넘으면 날짜를 붙인다
  static func time(_ slot: CalendarOverlap.Slot) -> String {
    range(start: slot.start, end: slot.end, isAllDay: slot.isAllDay)
  }

  /// 개인 일정의 시각 글(같은 모양)
  static func time(_ event: CalendarOverlap.Personal) -> String {
    range(start: event.start, end: event.end, isAllDay: event.isAllDay)
  }

  static func eventTitle(_ event: CalendarOverlap.Personal) -> String {
    ActivityLabels.nonEmpty(event.title) ?? "제목 없는 일정"
  }

  private static func range(start: Date, end: Date, isAllDay: Bool) -> String {
    if isAllDay { return "종일" }
    let startDay = CalendarDay.today(now: start)
    let endDay = CalendarDay.today(now: end)
    let startTime = clock(start)
    if end == start { return startTime }
    if startDay == endDay { return "\(startTime) ~ \(clock(end))" }
    return
      "\(startDay.month)월 \(startDay.day)일 \(startTime) ~ \(endDay.month)월 \(endDay.day)일 \(clock(end))"
  }

  private static func clock(_ date: Date) -> String {
    let parts = CalendarDay.seoul.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
  }
}
