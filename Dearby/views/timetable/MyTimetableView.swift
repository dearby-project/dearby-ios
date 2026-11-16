import SwiftUI

/// 홈의 "오늘 시간표" 단추와 오늘 카드에서 여는 내 시간표로 가는 값
struct MyTimetableDestination: Hashable {}

/// 내 시간표(서버 timetable.md "내 시간표", 계약 02 "내 시간표"): 확정된 참가자인 모든 활동의 한 주(월~일). 위의 요일 줄에서 날을 고르고
/// (칸이 있는 날에 점) 그날의 칸을 시작 순서로 보인다. 칸은 활동 이름 · 일정 · 시각 · 장소이고 다른 칸과 겹치면 `겹쳐요`,
/// 아래에 그 칸의 내 일정 줄(고를 것이 남은 시간대는 제목 없이). 칸을 누르면 그 활동의 시간표.
/// "이 일정만" 고친 칸은 `바뀐 일정`(바꾼 제목 · 장소), 보강은 `보강`, 그날 취소된 회차는 줄을 그어, 쉬는 날은 `쉬는 날` 줄로 보인다
/// (`ScheduleChangesStore`: 시간표 응답에는 이 표시가 없어 활동마다 일정과 쉬는 날을 따로 받는다)
struct MyTimetableView: View {
  @Environment(SessionStore.self) private var session
  @State private var store = MyWeekTimetableStore()
  @State private var changes = ScheduleChangesStore()
  /// 확정된 참가자인 활동(이번 주에 칸이 없어도 취소 · 쉬는 날을 찾으려고)
  @State private var mine = MyActivitiesStore(query: .profile)
  @State private var selected = CalendarDay.today()

  var body: some View {
    VStack(spacing: 0) {
      weekHeader
      content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("내 시간표")
    .toolbarVisibility(.hidden, for: .tabBar)
    .task(id: session.userID) {
      await store.load(using: session)
      #if DEBUG
        // 가짜 데이터의 날(11월 19일)이 들어 있는 주를 연다
        // `DEARBY_FIXTURE_DAY=2026-11-20`처럼 고른 날을 바꾼다
        if DebugFixtures.isOn,
          let day = DebugFixtures.value("DAY").flatMap(CalendarDay.init(isoDate:))
            ?? CalendarDay(year: 2026, month: 11, day: 19)
        {
          selected = day
          store = MyWeekTimetableStore(today: day)
          await store.load(using: session)
        }
      #endif
      await loadChanges()
    }
  }

  private func loadChanges() async {
    await mine.load(using: session)
    var sources = mine.items.filter { $0.status == .participating || $0.status == .waiting }.map {
      ScheduleChangesStore.Source(activityID: $0.activityId, name: $0.activity.name)
    }
    sources += store.blocks.map {
      ScheduleChangesStore.Source(activityID: $0.activityId, name: $0.activityName)
    }
    #if DEBUG
      if DebugFixtures.isOn {
        sources.append(
          .init(activityID: DebugFixtures.bootcampActivityID, name: "개발 부트캠프 14기"))
      }
    #endif
    await changes.load(sources, using: session)
  }

  private var weekHeader: some View {
    VStack(spacing: 10) {
      HStack {
        Button {
          Task { await move(-1) }
        } label: {
          Image(systemName: "chevron.left").frame(width: 44, height: 44)
        }
        .accessibilityLabel("지난주")
        Spacer()
        Text(weekTitle)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        Spacer()
        Button {
          Task { await move(1) }
        } label: {
          Image(systemName: "chevron.right").frame(width: 44, height: 44)
        }
        .accessibilityLabel("다음 주")
      }
      HStack(spacing: 4) {
        ForEach(store.days, id: \.self) { day in
          dayButton(day)
        }
      }
    }
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.bottom, 8)
    .overlay(alignment: .bottom) { Rectangle().fill(Color(.divider)).frame(height: 0.5) }
  }

  private var weekTitle: String {
    let today = CalendarDay.today()
    guard let first = store.days.first, let last = store.days.last else { return "" }
    return
      "\(first.text(.parenthesized, today: today)) ~ \(last.text(.parenthesized, today: today))"
  }

  private func dayButton(_ day: CalendarDay) -> some View {
    let isSelected = day == selected
    let hasBlocks = !store.blocks(on: day).isEmpty
    let isToday = day == CalendarDay.today()
    return Button {
      selected = day
    } label: {
      VStack(spacing: 4) {
        Text(Self.weekday(day))
          .dearbyText(.micro)
          .foregroundStyle(Color(isSelected ? .white : .textSecondary))
        Text("\(day.day)")
          .dearbyText(.innerTitle)
          .foregroundStyle(
            isSelected ? Color.white : isToday ? Color.accentColor : Color(.textPrimary))
        Circle()
          .fill(hasBlocks ? (isSelected ? Color.white : Color.accentColor) : .clear)
          .frame(width: 5, height: 5)
      }
      .frame(maxWidth: .infinity, minHeight: 56)
      .background(
        isSelected ? Color(.tealFill) : .clear, in: .rect(cornerRadius: DearbyRadius.control)
      )
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(day.text(.full, today: .today()))
    .accessibilityValue(hasBlocks ? "일정 있음" : "")
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }

  @ViewBuilder
  private var content: some View {
    switch store.status {
    case .loading:
      ProgressView()
    case .failed(let message):
      ContentUnavailableView {
        Label("시간표를 불러오지 못했어요", systemImage: "calendar.badge.exclamationmark")
      } description: {
        Text(message)
      } actions: {
        Button("다시 시도") { Task { await store.load(using: session) } }
          .buttonStyle(.dearby())
      }
    case .loaded:
      let blocks = store.blocks(on: selected)
      let cancelled = changes.cancellations(on: selected)
      let holidays = changes.holidays(on: selected)
      if blocks.isEmpty, cancelled.isEmpty, holidays.isEmpty {
        ContentUnavailableView(
          "이날은 일정이 없어요", systemImage: "calendar",
          description: Text("참가가 확정된 활동의 일정이 여기에 모여요"))
      } else {
        List {
          // 줄의 면은 화면 바탕색이다(목록에 붙이면 줄까지 닿지 않아 다크에서 순검정이 된다)
          Group {
            if !holidays.isEmpty || !cancelled.isEmpty {
              Section {
                ForEach(holidays) { mark in
                  ScheduleChangeLine(
                    holiday: mark.holiday, today: .today(), activityName: mark.activityName)
                }
                ForEach(cancelled) { item in
                  ScheduleChangeLine(
                    exception: item.exception, schedule: item.schedule, today: .today(),
                    activityName: item.activityName)
                }
              }
              .listRowInsets(.dearbyRow)
            }
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
              Section {
                NavigationLink(value: ActivityTimetableDestination(activityID: block.activityId)) {
                  blockHead(block)
                }
                .listRowInsets(.dearbyRow)
                ForEach(Array(block.entries.enumerated()), id: \.offset) { _, entry in
                  NavigationLink(
                    value: ActivityTimetableDestination(
                      activityID: block.activityId, startsWithAll: entry.isChoice)
                  ) {
                    TimetableEntryRow(entry: entry, groups: [], showsChevron: false) {}
                      .allowsHitTesting(false)
                  }
                  .listRowInsets(.dearbyRow)
                }
              }
            }
          }
          .dearbyRowSurface()
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
      }
    }
  }

  private func blockHead(_ block: TimetableBlock) -> some View {
    let change = changes.change(
      activityID: block.activityId, scheduleID: block.scheduleId, on: block.from?.day)
    return VStack(alignment: .leading, spacing: 3) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(block.activityName)
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
        if block.overlapping { DearbyBadge("겹쳐요", kind: .muted) }
        if change != nil {
          DearbyBadge(
            ScheduleChangeLabels.changed, kind: .mint, systemImage: "arrow.triangle.2.circlepath")
        } else if changes.isMakeup(activityID: block.activityId, scheduleID: block.scheduleId) {
          DearbyBadge(ScheduleChangeLabels.makeup, kind: .mint)
        }
      }
      // 시간표 응답의 칸은 바꾼 시각만 담고 바꾼 제목 · 장소는 일정의 것이라 회차 예외의 값으로 덮는다
      let meta = ActivityTimelineLabels.join([
        ActivityLabels.nonEmpty(change?.title) ?? block.title,
        TimetableLabels.momentRange(block.from, block.to),
        ActivityLabels.placeLine(change?.place ?? block.place),
      ])
      if !meta.isEmpty {
        Text(meta).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func move(_ weeks: Int) async {
    await store.move(weeks: weeks, using: session)
    selected = store.days.first ?? selected
    await loadChanges()
  }

  private static func weekday(_ day: CalendarDay) -> String {
    let index = CalendarDay.seoul.component(.weekday, from: day.date(at: .startOfDay)) - 1
    return ["일", "월", "화", "수", "목", "금", "토"][index]
  }
}
