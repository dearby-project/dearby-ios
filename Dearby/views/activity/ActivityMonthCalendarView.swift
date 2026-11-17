import SwiftUI

/// 일정 달력(계약 02 "활동의 시간표" 프로그램의 달력 보기, DECISIONS 2026-11-17 "구글 캘린더처럼"): 한 달을 칸 구분선 격자로 보이고
/// 날짜 숫자는 칸 위, 칸 안에 일정 막대(모서리 4, 높이 18, 제목 12 한 줄 말줄임)를 놓는다. 종류별 색은 일정 청록 · 바뀐 일정과 보강 호박 ·
/// 취소 빨강 + 취소선 · 과제 마감 짙은 색이고 쉬는 날은 칸 바탕을 옅게 칠한다. 여러 날 일정은 주 안에서 이어진 막대이고 칸에 다 못 담으면 `+n`.
/// 칸이 좁아도 막대는 늘 보인다(칸 폭 7등분, 제목만 줄어듦). 날짜를 누르면 아래에 그날 목록이 나온다. 달은 좌우 단추로 넘긴다.
/// 처음 달은 활동이 진행 중이면 이번 달, 아니면 가장 이른 일정이 있는 달이다(계약)
struct ActivityMonthCalendarView: View {
  let activityName: String
  let schedules: [ActivitySchedule]
  let assignments: [ActivityAssignment]
  let holidays: [ActivityHoliday]
  @State private var month: YearMonth
  @State private var selected: CalendarDay
  @Environment(\.colorScheme) private var colorScheme

  private static let lanes = 3
  private static let laneHeight: CGFloat = 18
  private static let laneGap: CGFloat = 2
  private static let dateHeight: CGFloat = 26
  private static let moreHeight: CGFloat = 14

  init(
    activityName: String, schedules: [ActivitySchedule], assignments: [ActivityAssignment],
    holidays: [ActivityHoliday]
  ) {
    self.activityName = activityName
    self.schedules = schedules
    self.assignments = assignments
    self.holidays = holidays
    let today = CalendarDay.today()
    let bars = ScheduleCalendar.bars(
      schedules: schedules, assignments: assignments, holidays: holidays, today: today)
    let inThisMonth = bars.contains {
      ($0.from.year, $0.from.month) <= (today.year, today.month)
        && ($0.to.year, $0.to.month) >= (today.year, today.month)
    }
    let anchor = inThisMonth ? today : (bars.first?.from ?? today)
    _month = State(initialValue: YearMonth(year: anchor.year, month: anchor.month))
    _selected = State(initialValue: inThisMonth ? today : anchor)
  }

  var body: some View {
    let today = CalendarDay.today()
    let bars = ScheduleCalendar.bars(
      schedules: schedules, assignments: assignments, holidays: holidays, today: today)
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        header
        weekdayRow
        grid(bars: bars, today: today)
        legend
        dayList(bars: bars, today: today)
      }
      .padding(.bottom, 24)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("달력")
    .toolbarVisibility(.hidden, for: .tabBar)
  }

  // MARK: 머리 · 요일

  private var header: some View {
    HStack {
      Button {
        move(-1)
      } label: {
        Image(systemName: "chevron.left").frame(width: 44, height: 44)
      }
      .accessibilityLabel("지난달")
      Spacer()
      VStack(spacing: 0) {
        Text(month.label)
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
        Text(activityName)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
      }
      Spacer()
      Button {
        move(1)
      } label: {
        Image(systemName: "chevron.right").frame(width: 44, height: 44)
      }
      .accessibilityLabel("다음달")
    }
    .padding(.horizontal, 8)
  }

  private var weekdayRow: some View {
    HStack(spacing: 0) {
      ForEach(Array(["일", "월", "화", "수", "목", "금", "토"].enumerated()), id: \.offset) {
        index, name in
        Text(name)
          .dearbyText(.microSemibold)
          .foregroundStyle(Color(index == 0 ? .danger : .textSecondary))
          .frame(maxWidth: .infinity, minHeight: 28)
      }
    }
    .overlay(alignment: .top) { line }
  }

  private var line: some View {
    Rectangle().fill(Color(.divider)).frame(height: 0.5)
  }

  // MARK: 격자

  private func grid(bars: [ScheduleCalendar.Bar], today: CalendarDay) -> some View {
    let weeks = ScheduleCalendar.weeks(of: month.year, month: month.month)
    return VStack(spacing: 0) {
      ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
        weekRow(week, bars: bars, today: today)
      }
    }
    .overlay(alignment: .top) { line }
    .overlay(alignment: .bottom) { line }
  }

  private var rowHeight: CGFloat {
    Self.dateHeight + CGFloat(Self.lanes) * (Self.laneHeight + Self.laneGap) + Self.moreHeight
  }

  private func weekRow(_ week: [CalendarDay], bars: [ScheduleCalendar.Bar], today: CalendarDay)
    -> some View
  {
    let segments = ScheduleCalendar.segments(in: week, bars: bars)
    return GeometryReader { geometry in
      let cell = geometry.size.width / 7
      ZStack(alignment: .topLeading) {
        // 칸: 바탕(쉬는 날은 옅게) · 구분선 · 날짜
        HStack(spacing: 0) {
          ForEach(week, id: \.self) { day in
            dayCell(day, today: today, bars: bars, segments: segments)
          }
        }
        // 막대(줄마다 위에서 아래로)
        ForEach(segments.filter { $0.lane < Self.lanes }) { segment in
          bar(segment)
            .frame(width: cell * CGFloat(segment.length) - 2, height: Self.laneHeight)
            .offset(
              x: cell * CGFloat(segment.column) + 1,
              y: Self.dateHeight + CGFloat(segment.lane) * (Self.laneHeight + Self.laneGap)
            )
            .allowsHitTesting(false)
        }
      }
    }
    .frame(height: rowHeight)
    .overlay(alignment: .bottom) { line }
  }

  private func dayCell(
    _ day: CalendarDay, today: CalendarDay, bars: [ScheduleCalendar.Bar],
    segments: [ScheduleCalendar.Segment]
  ) -> some View {
    let inMonth = day.month == month.month
    let isToday = day == today
    let isSelected = day == selected
    let holiday = holidays.first { $0.contains(day) }
    // 이 날 칸에 다 못 보인 막대 수(줄이 `lanes` 이상인 조각)
    let hidden = segments.filter {
      $0.lane >= Self.lanes && $0.column <= day.weekdayIndex
        && day.weekdayIndex < $0.column + $0.length
    }.count
    return Button {
      selected = day
    } label: {
      VStack(spacing: 0) {
        Text("\(day.day)")
          .dearbyText(.microSemibold)
          .monospacedDigit()
          .foregroundStyle(
            isToday
              ? Color.white
              : (day.weekdayIndex == 0 && inMonth)
                ? Color(.danger) : Color(inMonth ? .textPrimary : .textSecondary)
          )
          .frame(width: 22, height: 22)
          .background {
            if isToday {
              Circle().fill(Color(.tealFill))
            } else if isSelected {
              Circle().strokeBorder(Color(.tealFill), lineWidth: 1.5)
            }
          }
          .padding(.top, 2)
          .frame(height: Self.dateHeight, alignment: .top)
        Spacer(minLength: 0)
        if hidden > 0 {
          Text("+\(hidden)")
            .font(.custom("Pretendard-SemiBold", size: 10, relativeTo: .caption2))
            .foregroundStyle(Color(.textSecondary))
            .frame(height: Self.moreHeight)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(
        holiday != nil ? Color(.textPrimary).opacity(0.06) : Color.clear
      )
      .overlay(alignment: .leading) {
        Rectangle().fill(Color(.divider)).frame(width: 0.5)
      }
      .overlay {
        if isSelected && !isToday {
          Rectangle().fill(Color(.tealFill).opacity(0.06))
        }
      }
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken(day, bars: bars, holiday: holiday))
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  private func spoken(_ day: CalendarDay, bars: [ScheduleCalendar.Bar], holiday: ActivityHoliday?)
    -> String
  {
    let titles = bars.filter { $0.covers(day) }.map(\.title)
    var parts = [day.text(.full, today: .today())]
    if let holiday {
      parts.append(ScheduleChangeLabels.holiday + (holiday.name.map { " \($0)" } ?? ""))
    }
    if !titles.isEmpty { parts.append(titles.joined(separator: ", ")) }
    return parts.joined(separator: ", ")
  }

  // MARK: 막대

  private func bar(_ segment: ScheduleCalendar.Segment) -> some View {
    let style = Style(segment.bar.kind, dark: colorScheme == .dark)
    let shape = UnevenRoundedRectangle(
      topLeadingRadius: segment.continuesBefore ? 0 : 4,
      bottomLeadingRadius: segment.continuesBefore ? 0 : 4,
      bottomTrailingRadius: segment.continuesAfter ? 0 : 4,
      topTrailingRadius: segment.continuesAfter ? 0 : 4, style: .continuous)
    return Text(segment.bar.title)
      .font(.custom("Pretendard-SemiBold", size: 12, relativeTo: .caption))
      .strikethrough(segment.bar.kind == .cancelled)
      .foregroundStyle(style.text)
      .lineLimit(1)
      .padding(.horizontal, 4)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .background(style.fill, in: shape)
  }

  /// 종류별 막대 색. 다크에서는 밝은 면 + 어두운 글자로 4.5:1을 지킨다
  private struct Style {
    let fill: Color
    let text: Color

    init(_ kind: ScheduleCalendar.Kind, dark: Bool) {
      switch kind {
      case .schedule:
        fill = Color(.tealFill)
        text = .white
      case .changed:
        fill = dark ? Color(red: 0xE8 / 255, green: 0xA8 / 255, blue: 0x45 / 255) : Color(.amber)
        text = dark ? Color(red: 0x1A / 255, green: 0x12 / 255, blue: 0) : .white
      case .cancelled:
        fill = dark ? Color(.danger) : Color(.danger)
        text = dark ? Color(red: 0x1A / 255, green: 0x0B / 255, blue: 0x0A / 255) : .white
      case .deadline:
        fill =
          dark
          ? Color(red: 0xE6 / 255, green: 0xEA / 255, blue: 0xEA / 255)
          : Color(red: 0x26 / 255, green: 0x2D / 255, blue: 0x2E / 255)
        text = dark ? Color(red: 0x0F / 255, green: 0x11 / 255, blue: 0x12 / 255) : .white
      }
    }
  }

  // MARK: 범례 · 그날 목록

  private var legend: some View {
    let items: [(ScheduleCalendar.Kind, String)] = [
      (.schedule, "일정"), (.changed, "바뀜 · 보강"), (.cancelled, "취소"), (.deadline, "과제 마감"),
    ]
    return ViewThatFits(in: .horizontal) {
      legendRow(items)
      VStack(alignment: .leading, spacing: 6) {
        legendRow(Array(items.prefix(2)))
        legendRow(Array(items.suffix(2)))
      }
    }
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.top, 12)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("범례: 일정, 바뀐 일정과 보강, 취소, 과제 마감, 쉬는 날은 칸 바탕이 옅어요")
  }

  private func legendRow(_ items: [(ScheduleCalendar.Kind, String)]) -> some View {
    HStack(spacing: 12) {
      ForEach(items, id: \.1) { kind, name in
        HStack(spacing: 5) {
          let style = Style(kind, dark: colorScheme == .dark)
          RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(style.fill)
            .frame(width: 22, height: 10)
          Text(name).dearbyText(.micro).foregroundStyle(Color(.textSecondary))
        }
      }
      if items.count > 2 || items.first?.1 == "일정" {
        HStack(spacing: 5) {
          RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(Color(.textPrimary).opacity(0.06))
            .overlay {
              RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(
                Color(.divider), lineWidth: 0.5)
            }
            .frame(width: 22, height: 10)
          Text("쉬는 날").dearbyText(.micro).foregroundStyle(Color(.textSecondary))
        }
      }
    }
  }

  @ViewBuilder
  private func dayList(bars: [ScheduleCalendar.Bar], today: CalendarDay) -> some View {
    let items = bars.filter { $0.covers(selected) }
    let holiday = holidays.first { $0.contains(selected) }
    VStack(alignment: .leading, spacing: 10) {
      Text(selected.text(.full, today: today))
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityAddTraits(.isHeader)
      if let holiday {
        Label(
          ScheduleChangeLabels.holidayText(holiday, today: today), systemImage: "moon.zzz"
        )
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
      }
      if items.isEmpty && holiday == nil {
        Text("이날은 일정이 없어요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      ForEach(items) { item in
        HStack(alignment: .top, spacing: 10) {
          RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(Style(item.kind, dark: colorScheme == .dark).fill)
            .frame(width: 4)
          VStack(alignment: .leading, spacing: 2) {
            Text(item.title)
              .dearbyText(.innerTitle)
              .foregroundStyle(Color(.textPrimary))
              .strikethrough(item.kind == .cancelled)
            if let label = Self.kindLabel(item.kind) {
              Text(label).dearbyText(.microBold).foregroundStyle(Color(.textSecondary))
            }
            if let detail = item.detail, !detail.isEmpty {
              Text(detail).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
      }
    }
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.top, 20)
  }

  private static func kindLabel(_ kind: ScheduleCalendar.Kind) -> String? {
    switch kind {
    case .schedule: nil
    case .changed: ScheduleChangeLabels.changed
    case .cancelled: ScheduleChangeLabels.cancelled
    case .deadline: "과제 마감"
    }
  }

  private func move(_ delta: Int) {
    let index = month.year * 12 + (month.month - 1) + delta
    month = YearMonth(year: index / 12, month: index % 12 + 1)
  }
}
