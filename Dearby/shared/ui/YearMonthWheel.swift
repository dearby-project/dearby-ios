import SwiftUI
import UIKit

/// 연 · 월 휠. SwiftUI `DatePicker`에는 월만 고르는 모드가 없어(`date` · `hourAndMinute`뿐) UIKit의 `UIDatePicker`(`.yearAndMonth`)를 감싼다.
/// 한국어 표기 · 글자 크기 · VoiceOver는 시스템이 맡는다. 연도는 `years` 안이고, 이미 고른 값이 밖이면 그 연도까지 넓힌다
struct YearMonthWheel: UIViewRepresentable {
  @Binding var selection: YearMonth
  var years: ClosedRange<Int>
  var accessibilityLabel: String

  /// 달력은 늘 그레고리력 · UTC로 맞춘다(사용자 달력이 불교력이어도 `YearMonth`의 연은 서양력이다)
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    return calendar
  }()

  private static func date(_ value: YearMonth) -> Date {
    calendar.date(from: DateComponents(year: value.year, month: value.month, day: 1, hour: 12))
      ?? .now
  }

  func makeCoordinator() -> Coordinator { Coordinator(self) }

  func makeUIView(context: Context) -> UIDatePicker {
    let picker = UIDatePicker()
    picker.calendar = Self.calendar
    picker.timeZone = Self.calendar.timeZone
    picker.datePickerMode = .yearAndMonth
    picker.preferredDatePickerStyle = .wheels
    picker.addTarget(
      context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
    picker.accessibilityLabel = accessibilityLabel
    return picker
  }

  func updateUIView(_ picker: UIDatePicker, context: Context) {
    context.coordinator.parent = self
    let lower = min(years.lowerBound, selection.year)
    let upper = max(years.upperBound, selection.year)
    picker.minimumDate = Self.date(YearMonth(year: lower, month: 1))
    picker.maximumDate = Self.date(YearMonth(year: upper, month: 12))
    let date = Self.date(selection)
    // 같은 값을 다시 넣으면 휠이 움직이다 멈춘다
    if Self.value(of: picker.date) != selection { picker.setDate(date, animated: false) }
  }

  fileprivate static func value(of date: Date) -> YearMonth {
    let parts = calendar.dateComponents([.year, .month], from: date)
    return YearMonth(year: parts.year ?? 2000, month: parts.month ?? 1)
  }

  final class Coordinator: NSObject {
    var parent: YearMonthWheel

    init(_ parent: YearMonthWheel) {
      self.parent = parent
    }

    @objc func changed(_ picker: UIDatePicker) {
      parent.selection = YearMonthWheel.value(of: picker.date)
    }
  }
}
