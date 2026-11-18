import Foundation

/// D-n 표기 규칙(2026-11-17 결정, 평가 2.5, 2026-11-18 인터페이스 점검으로 앱 전체에 통일): `D-n · 무엇`, 0일은 `오늘 · 무엇`,
/// 14일을 넘게 남으면 `12월 23일 (수) · 무엇`. 하루 안으로 남았을 때의 `4시간 19분 후`는 시간 · 분 그대로 둔다(코어가 24시간 이하는 날 수로 세지 않는다).
/// 모든 D-n 글자는 이 열거형을 거친다: 화면에서 `"D-\(n)"`을 직접 이어 붙이지 않는다
nonisolated enum DayCount {
  /// 이 날수까지는 D-n, 넘으면 날짜
  static let limit = 14

  /// 오늘(0일)의 글자
  static let today = "오늘"

  /// 코어가 만든 남은 시간 글자(`D-45` · `D-3` · `D-DAY` · `4시간 19분 후`)를 규칙에 맞춘다: 당일(`D-DAY` · `D-0`)은 `오늘`,
  /// 14일을 넘으면 날짜. D-n이 아니거나 14 이하면 그대로
  static func limited(_ value: String, today: CalendarDay = .today()) -> String {
    if value == "D-DAY" || value == "D-0" { return Self.today }
    guard value.hasPrefix("D-"), let days = Int(value.dropFirst(2)), days > limit,
      let day = today.adding(days: days)
    else { return value }
    return day.text(.parenthesized, today: today)
  }

  /// 날짜 수에서 만든 글자(날짜 소제목 옆처럼 날짜가 이미 보이는 자리): 0일 `오늘`, 14일 이하 `D-n`, 그보다 멀면 nil(날짜가 이미 있다)
  static func text(daysLeft days: Int) -> String? {
    if days == 0 { return today }
    return (1...limit).contains(days) ? "D-\(days)" : nil
  }

  /// `D-3 · 발표`. `what`이 비면 남은 시간만
  static func badge(_ value: String, what: String?, today: CalendarDay = .today()) -> String {
    let text = limited(value, today: today)
    guard let what, !what.isEmpty else { return text }
    return "\(text) · \(what)"
  }

  /// 화면 읽기: `D-3 · 발표`는 `3일 후 발표`, 날짜는 `11월 20일 (금) 시작`
  static func spoken(_ value: String, what: String?, today: CalendarDay = .today()) -> String {
    let text = limited(value, today: today)
    let head = text.hasPrefix("D-") ? "\(text.dropFirst(2))일 후" : text
    return [head, what].compactMap { $0 }.joined(separator: " ")
  }
}
