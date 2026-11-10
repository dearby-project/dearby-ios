import Foundation

/// 달력의 하루(연 · 월 · 일). 기기 시간대와 상관없이 서울(Asia/Seoul) 달력으로 센다:
/// 서버가 주는 날짜(`2026-11-09`)가 서울의 달력 날짜이고, 날짜 소제목과 D-day도 서울 날짜 기준이다
nonisolated struct CalendarDay: Hashable, Comparable, Sendable {
  let year: Int
  let month: Int
  let day: Int

  /// 날짜를 글로 쓰는 두 꼴
  enum TextStyle: Sendable {
    /// `11월 9일 (월)`
    case parenthesized
    /// `11월 9일 월요일`
    case full
  }

  static let seoul: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? TimeZone(secondsFromGMT: 9 * 3600)!
    return calendar
  }()

  private static let weekdayNames = ["일", "월", "화", "수", "목", "금", "토"]

  /// 실제로 있는 날짜만(`2026-02-30`은 nil). 연은 네 자리(1000~9999)
  init?(year: Int, month: Int, day: Int) {
    guard (1000...9999).contains(year),
      let date = Self.seoul.date(
        from: DateComponents(year: year, month: month, day: day, hour: 12)),
      Self.seoul.dateComponents([.year, .month, .day], from: date)
        == DateComponents(year: year, month: month, day: day)
    else { return nil }
    self.year = year
    self.month = month
    self.day = day
  }

  /// 서버 모양 `yyyy-MM-dd`만 받는다
  init?(isoDate text: String) {
    let bytes = Array(text.utf8)
    guard bytes.count == 10, bytes[4] == UInt8(ascii: "-"), bytes[7] == UInt8(ascii: "-") else {
      return nil
    }
    func number(_ range: Range<Int>) -> Int? {
      var value = 0
      for byte in bytes[range] {
        guard (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte) else { return nil }
        value = value * 10 + Int(byte - UInt8(ascii: "0"))
      }
      return value
    }
    guard let year = number(0..<4), let month = number(5..<7), let day = number(8..<10) else {
      return nil
    }
    self.init(year: year, month: month, day: day)
  }

  /// 지금 서울의 날짜
  static func today(now: Date = .now) -> CalendarDay {
    let parts = seoul.dateComponents([.year, .month, .day], from: now)
    return CalendarDay(year: parts.year ?? 2000, month: parts.month ?? 1, day: parts.day ?? 1)
      ?? CalendarDay(unchecked: 2000, 1, 1)
  }

  private init(unchecked year: Int, _ month: Int, _ day: Int) {
    self.year = year
    self.month = month
    self.day = day
  }

  var isoDate: String {
    String(format: "%04d-%02d-%02d", year, month, day)
  }

  /// 서울 달력으로 그날 `time`의 순간
  func date(at time: ClockTime) -> Date {
    Self.seoul.date(
      from: DateComponents(
        year: year, month: month, day: day, hour: time.hour, minute: time.minute)) ?? .distantPast
  }

  /// `other`까지 며칠인가(같은 날 0, 내일 1, 어제 -1)
  func days(until other: CalendarDay) -> Int {
    let from = Self.seoul.date(from: DateComponents(year: year, month: month, day: day)) ?? .now
    let to =
      Self.seoul.date(from: DateComponents(year: other.year, month: other.month, day: other.day))
      ?? .now
    return Self.seoul.dateComponents([.day], from: from, to: to).day ?? 0
  }

  /// 일요일 0 ~ 토요일 6
  private var weekdayIndex: Int {
    let date = Self.seoul.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    return (date.map { Self.seoul.component(.weekday, from: $0) } ?? 1) - 1
  }

  /// `11월 9일 (월)` · `11월 9일 월요일`. 올해(`today`의 해)가 아니면 앞에 `2027년`을 붙인다
  func text(_ style: TextStyle, today: CalendarDay) -> String {
    let name = Self.weekdayNames[weekdayIndex]
    let weekday =
      switch style {
      case .parenthesized: "(\(name))"
      case .full: "\(name)요일"
      }
    let prefix = year == today.year ? "" : "\(year)년 "
    return "\(prefix)\(month)월 \(day)일 \(weekday)"
  }

  static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
    (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
  }
}

/// 24시간제 시각(`17:00`). 서울의 벽시계 시각이다
nonisolated struct ClockTime: Hashable, Comparable, Sendable {
  let hour: Int
  let minute: Int

  init?(hour: Int, minute: Int) {
    guard (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
    self.hour = hour
    self.minute = minute
  }

  /// 서버 모양 `HH:mm`만 받는다
  init?(text: String) {
    let bytes = Array(text.utf8)
    guard bytes.count == 5, bytes[2] == UInt8(ascii: ":") else { return nil }
    let digits = [bytes[0], bytes[1], bytes[3], bytes[4]]
    guard digits.allSatisfy({ (UInt8(ascii: "0")...UInt8(ascii: "9")).contains($0) }) else {
      return nil
    }
    let numbers = digits.map { Int($0 - UInt8(ascii: "0")) }
    self.init(hour: numbers[0] * 10 + numbers[1], minute: numbers[2] * 10 + numbers[3])
  }

  var text: String {
    String(format: "%02d:%02d", hour, minute)
  }

  static let endOfDay = ClockTime(hour: 23, minute: 59)!
  static let startOfDay = ClockTime(hour: 0, minute: 0)!

  static func < (lhs: ClockTime, rhs: ClockTime) -> Bool {
    (lhs.hour, lhs.minute) < (rhs.hour, rhs.minute)
  }
}
