import Foundation

/// 연 · 월(`2025-03`). 작업 기간의 시작과 끝
nonisolated struct YearMonth: Hashable, Comparable, Sendable {
  let year: Int
  let month: Int

  init(year: Int, month: Int) {
    self.year = year
    self.month = min(max(month, 1), 12)
  }

  /// 서버 모양(`2025-03`)
  init?(apiValue: String) {
    let parts = apiValue.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 2, (1...12).contains(parts[1]) else { return nil }
    self.init(year: parts[0], month: parts[1])
  }

  static func current(calendar: Calendar = .current, now: Date = .now) -> YearMonth {
    let parts = calendar.dateComponents([.year, .month], from: now)
    return YearMonth(year: parts.year ?? 2000, month: parts.month ?? 1)
  }

  var apiValue: String {
    String(format: "%04d-%02d", year, month)
  }

  /// `2025년 3월`
  var label: String { "\(year)년 \(month)월" }

  static func < (lhs: YearMonth, rhs: YearMonth) -> Bool {
    (lhs.year, lhs.month) < (rhs.year, rhs.month)
  }
}
