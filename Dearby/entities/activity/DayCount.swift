import Foundation

/// D-n 표기 규칙(2026-11-17 결정, 평가 2.5): D-n에는 늘 "무엇까지"를 붙이고(`D-3 · 발표`), 14일을 넘게 남으면 D-n 대신 날짜로 쓴다(`12월 23일 · 시작`).
/// 하루 안으로 남았을 때의 `4시간 19분 후`는 그대로 둔다
nonisolated enum DayCount {
  /// 이 날수까지는 D-n, 넘으면 날짜
  static let limit = 14

  /// 코어가 만든 남은 시간 글자(`D-45` · `D-3` · `4시간 19분 후`)를 규칙에 맞춘다. D-n이 아니거나 14 이하면 그대로
  static func limited(_ value: String, today: CalendarDay = .today()) -> String {
    guard value.hasPrefix("D-"), let days = Int(value.dropFirst(2)), days > limit,
      let day = today.adding(days: days)
    else { return value }
    return day.text(.parenthesized, today: today)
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
