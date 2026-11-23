import SwiftUI

/// 일정 달력(계약 02 "활동의 시간표" 프로그램의 달력 보기, DECISIONS 2026-11-17 "구글 캘린더처럼"): 한 달을 칸 구분선 격자로 보이고
/// 날짜 숫자는 칸 위, 칸 안에 일정 막대(모서리 4, 높이 18, 제목 12 한 줄 말줄임)를 놓는다. 종류별 색은 일정 청록 · 바뀐 일정과 보강 호박 ·
/// 취소 빨강 + 취소선 · 과제 마감 짙은 색이고 쉬는 날은 칸 바탕을 옅게 칠하고 날짜 옆에 `moon.zzz` 기호를 단다(색만으로 구분하지 않는다).
/// 여러 날 일정은 주 안에서 이어진 막대이고 칸에 다 못 담으면 `+n`. 칸이 좁아도 막대는 늘 보인다(칸 폭 7등분, 제목만 줄어듦).
/// 칸 높이 · 막대 · 날짜 원은 글자 크기와 함께 커진다(`ScaledMetric`). 접근성 글자 크기에서는 칸이 막대를 담을 수 없어
/// 막대 대신 종류별 점과 일정 개수를 보이고 제목은 아래 그날 목록이 맡는다. 날짜를 누르면 아래에 그날 목록이 나온다. 달은 좌우 단추로 넘긴다.
/// 처음 달은 활동이 진행 중이면 이번 달, 아니면 가장 이른 일정이 있는 달이다(계약).
/// 활동 상세의 `일정` 카드 안에 놓인다(카드 제목 줄의 달력 · 목록 아이콘 전환, `ActivityTimelineSections`): 격자는 카드 안쪽 여백을 넘어 카드 폭을 다 쓴다
struct ActivityMonthCalendarView: View {
  let activityName: String
  let schedules: [ActivitySchedule]
  let assignments: [ActivityAssignment]
  let holidays: [ActivityHoliday]
  /// 일정이 장소를 따로 적지 않았을 때 물려받는 활동의 장소
  let activityPlace: ActivityPlace?
  @State private var month: YearMonth
  @State private var selected: CalendarDay
  /// 그날 목록에서 누른 일정(일정 상세 시트)
  @State private var openedStop: ScheduleStop?
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .caption) private var laneHeight: CGFloat = 18
  @ScaledMetric(relativeTo: .caption) private var dateHeight: CGFloat = 26
  @ScaledMetric(relativeTo: .caption) private var dateCircle: CGFloat = 22
  @ScaledMetric(relativeTo: .caption) private var moreHeight: CGFloat = 14
  /// 카드 안쪽 여백(`DearbySectionCard`). 격자는 이만큼 바깥으로 나가 카드 폭을 다 쓴다
  private static let cardInset: CGFloat = 20
  private static let lanes = 3
  private static let laneGap: CGFloat = 2

  /// 접근성 글자 크기: 막대를 못 담아 점 · 개수로 바꾼다
  private var showsDots: Bool { typeSize.isAccessibilitySize }

  init(
    activityName: String, schedules: [ActivitySchedule], assignments: [ActivityAssignment],
    holidays: [ActivityHoliday], activityPlace: ActivityPlace? = nil
  ) {
    self.activityName = activityName
    self.schedules = schedules
    self.assignments = assignments
    self.holidays = holidays
    self.activityPlace = activityPlace
    let today = CalendarDay.today()
    let bars = Self.makeBars(
      schedules: schedules, assignments: assignments, holidays: holidays,
      activityPlace: activityPlace, today: today)
    let inThisMonth = bars.contains {
      ($0.from.year, $0.from.month) <= (today.year, today.month)
        && ($0.to.year, $0.to.month) >= (today.year, today.month)
    }
    let anchor = inThisMonth ? today : (bars.first?.from ?? today)
    _month = State(initialValue: YearMonth(year: anchor.year, month: anchor.month))
    _selected = State(initialValue: inThisMonth ? today : anchor)
  }

  /// 일정마다 장소가 다른 활동이면 그날 목록에 일정의 장소를 보인다
  private static func makeBars(
    schedules: [ActivitySchedule], assignments: [ActivityAssignment], holidays: [ActivityHoliday],
    activityPlace: ActivityPlace?, today: CalendarDay
  ) -> [ScheduleCalendar.Bar] {
    ScheduleCalendar.bars(
      schedules: schedules, assignments: assignments, holidays: holidays, today: today,
      activityPlace: activityPlace,
      showsPlace: SchedulePlaces.varies(schedules, activityPlace: activityPlace, today: today))
  }

  var body: some View {
    let today = CalendarDay.today()
    let bars = Self.makeBars(
      schedules: schedules, assignments: assignments, holidays: holidays,
      activityPlace: activityPlace, today: today)
    VStack(alignment: .leading, spacing: 0) {
      header
      VStack(spacing: 0) {
        weekdayRow
        grid(bars: bars, today: today)
      }
      // 격자의 칸이 7등분이라 카드 안쪽 여백만큼 바깥으로 내보내 칸 폭을 넓힌다
      .padding(.horizontal, -Self.cardInset)
      .dynamicTypeSize(...DynamicTypeSize.accessibility2)
      legend
      dayList(bars: bars, today: today)
    }
    .sheet(item: $openedStop) { ScheduleDetailSheet(stop: $0) }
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
    // 점 · 개수 모양에서는 날짜 아래 한 줄이면 된다
    showsDots
      ? dateHeight + moreHeight + 8
      : dateHeight + CGFloat(Self.lanes) * (laneHeight + Self.laneGap) + moreHeight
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
        // 막대(줄마다 위에서 아래로). 접근성 글자 크기에서는 막대 대신 칸 안의 점 · 개수가 일정을 알린다
        if !showsDots {
          ForEach(segments.filter { $0.lane < Self.lanes }) { segment in
            bar(segment)
              .frame(width: cell * CGFloat(segment.length) - 2, height: laneHeight)
              .offset(
                x: cell * CGFloat(segment.column) + 1,
                y: dateHeight + CGFloat(segment.lane) * (laneHeight + Self.laneGap)
              )
              .allowsHitTesting(false)
          }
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
          .frame(width: dateCircle, height: dateCircle)
          .background {
            if isToday {
              Circle().fill(Color(.tealFill))
            } else if isSelected {
              Circle().strokeBorder(Color(.tealFill), lineWidth: 1.5)
            }
          }
          .padding(.top, 2)
          .frame(height: dateHeight, alignment: .top)
        Spacer(minLength: 0)
        if showsDots {
          dots(for: day, bars: bars, isHoliday: holiday != nil)
        } else if hidden > 0 {
          Text("+\(hidden)")
            .dearbyText(.microBold)
            .foregroundStyle(Color(.textSecondary))
            .frame(height: moreHeight)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(
        holiday != nil ? Color(.textPrimary).opacity(0.06) : Color.clear
      )
      .overlay(alignment: .leading) {
        Rectangle().fill(Color(.divider)).frame(width: 0.5)
      }
      // 쉬는 날은 칸 바탕 색만으로 구분하지 않는다(옅은 칠은 대비 1.13:1): 날짜 옆에 `moon.zzz` 기호
      .overlay(alignment: .topTrailing) {
        if holiday != nil, !showsDots {
          Image(systemName: "moon.zzz")
            .font(.caption2)
            .foregroundStyle(Color(.textSecondary))
            .padding(.top, 4)
            .padding(.trailing, 3)
            .accessibilityHidden(true)
        }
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

  /// 접근성 글자 크기의 칸 안 표시: 그날 있는 종류마다 점 하나와 일정 개수, 쉬는 날이면 `moon.zzz`(날짜 옆 자리가 없어 여기에 둔다).
  /// 제목은 칸을 누르면 아래 목록에 나온다
  @ViewBuilder
  private func dots(for day: CalendarDay, bars: [ScheduleCalendar.Bar], isHoliday: Bool)
    -> some View
  {
    let covering = bars.filter { $0.covers(day) }
    if !covering.isEmpty || isHoliday {
      let kinds = [ScheduleCalendar.Kind.schedule, .changed, .cancelled, .deadline].filter { kind in
        covering.contains { $0.kind == kind }
      }
      HStack(spacing: 3) {
        if isHoliday {
          Image(systemName: "moon.zzz").font(.caption2).foregroundStyle(Color(.textSecondary))
        }
        ForEach(kinds, id: \.self) { kind in
          Circle()
            .fill(Style(kind, dark: colorScheme == .dark).fill)
            .frame(width: 8, height: 8)
        }
        if !covering.isEmpty {
          Text("\(covering.count)")
            .dearbyText(.microBold)
            .foregroundStyle(Color(.textSecondary))
        }
      }
      .frame(height: moreHeight)
      .accessibilityHidden(true)
    }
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
      .font(.dearby(.microSemibold))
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
    // 항목 단위로 줄바꿈한다(큰 글씨에서 한 항목의 낱말이 줄 중간에서 꺾이지 않게 항목마다 `fixedSize`)
    return WrappingHStack(spacing: 12) {
      ForEach(items, id: \.1) { kind, name in
        HStack(spacing: 5) {
          let style = Style(kind, dark: colorScheme == .dark)
          RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(style.fill)
            .frame(width: 22, height: 10)
          Text(name).dearbyText(.micro).foregroundStyle(Color(.textSecondary))
        }
        .fixedSize(horizontal: false, vertical: true)
      }
      HStack(spacing: 5) {
        Image(systemName: "moon.zzz")
          .font(.caption2)
          .foregroundStyle(Color(.textSecondary))
        Text("쉬는 날").dearbyText(.micro).foregroundStyle(Color(.textSecondary))
      }
      .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.top, 12)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("범례: 일정, 바뀐 일정과 보강, 취소, 과제 마감, 쉬는 날은 달 기호가 붙어요")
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
        dayRow(item)
      }
    }
    .padding(.top, 20)
  }

  /// 그날 목록의 일정 한 줄. 일정 상세가 있는 줄(취소한 회차 · 과제 마감이 아닌 것)은 누르면 시트가 열린다
  @ViewBuilder
  private func dayRow(_ item: ScheduleCalendar.Bar) -> some View {
    if let stop = item.stop {
      Button {
        openedStop = stop
      } label: {
        dayRowContent(item, opens: true)
      }
      .buttonStyle(.dearbyPress)
      .accessibilityHint("일정 상세를 열어요")
    } else {
      dayRowContent(item, opens: false)
    }
  }

  private func dayRowContent(_ item: ScheduleCalendar.Bar, opens: Bool) -> some View {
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
      if opens { DearbyChevron() }
    }
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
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
