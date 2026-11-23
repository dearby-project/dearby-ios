import SwiftUI

/// 홈의 "오늘 시간표" 단추와 오늘 카드에서 여는 내 시간표로 가는 값
struct MyTimetableDestination: Hashable {}

/// 내 시간표(서버 timetable.md "내 시간표", 계약 02 "내 시간표"): 확정된 참가자인 모든 활동의 한 주(월~일). 위의 요일 줄에서 날을 고르고
/// (칸이 있는 날에 점) 그날의 칸을 시작 순서로 보인다. 칸은 활동 이름 · 일정 · 시각 · 장소이고 다른 칸과 겹치면 `겹쳐요`,
/// 아래에 그 칸의 내 일정 줄(고를 것이 남은 시간대는 제목 없이). 칸을 누르면 그 활동의 시간표.
/// "이 일정만" 고친 칸은 `바뀐 일정`, 보강은 `보강`, 취소된 회차는 `취소됨`과 줄 긋기, 쉬는 날과 겹친 칸은 `쉬는 날`(모두 칸에 실려 온다,
/// 서버 timetable.md "회차 예외"). 쉬는 날에는 반복 회차의 칸이 없어 그날은 `쉬는 날` 줄로 보인다(활동마다 쉬는 날만 받는다)
struct MyTimetableView: View {
  @Environment(SessionStore.self) private var session
  @State private var store = MyWeekTimetableStore()
  @State private var changes = ScheduleChangesStore()
  /// 확정된 참가자인 활동(이번 주에 칸이 없어도 취소 · 쉬는 날을 찾으려고)
  @State private var mine = MyActivitiesStore(query: .profile)
  @State private var selected = CalendarDay.today()
  /// 칸의 장소 줄을 눌러 연 일정 상세(시트)
  @State private var openedStop: ScheduleStop?

  var body: some View {
    VStack(spacing: 0) {
      weekHeader
      content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("내 시간표")
    .toolbarVisibility(.hidden, for: .tabBar)
    .sheet(item: $openedStop) { ScheduleDetailSheet(stop: $0) }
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
      ScheduleChangesStore.Source(
        activityID: $0.activityId, name: $0.activity.name, withSchedules: false)
    }
    sources += store.blocks.map {
      ScheduleChangesStore.Source(
        activityID: $0.activityId, name: $0.activityName, withSchedules: false)
    }
    #if DEBUG
      if DebugFixtures.isOn {
        sources.append(
          .init(
            activityID: DebugFixtures.bootcampActivityID, name: "개발 부트캠프 14기",
            withSchedules: false))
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
    .buttonStyle(.dearbyPress)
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
      let holidays = changes.holidays(on: selected)
      if blocks.isEmpty, holidays.isEmpty {
        ContentUnavailableView(
          "이날은 일정이 없어요", systemImage: "calendar",
          description: Text("참가가 확정된 활동의 일정이 여기에 모여요"))
      } else {
        List {
          // 줄의 면은 화면 바탕색이다(목록에 붙이면 줄까지 닿지 않아 다크에서 순검정이 된다)
          Group {
            if !holidays.isEmpty {
              Section {
                ForEach(holidays) { mark in
                  ScheduleChangeLine(
                    holiday: mark.holiday, today: .today(), activityName: mark.activityName)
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
                if !block.cancelled, let place = SchedulePlaces.usable(block.place) {
                  placeRow(block, place: place)
                    .listRowInsets(.dearbyRow)
                }
                ForEach(Array(block.entries.enumerated()), id: \.offset) { _, entry in
                  NavigationLink(
                    value: ActivityTimetableDestination(
                      activityID: block.activityId, startsWithAll: entry.isChoice)
                  ) {
                    TimetableEntryRow(entry: entry, groups: []) {}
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
    VStack(alignment: .leading, spacing: 3) {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(block.activityName)
          .dearbyText(.headline)
          .foregroundStyle(Color(block.cancelled ? .textSecondary : .textPrimary))
          .strikethrough(block.cancelled)
        if block.overlapping { DearbyBadge("겹쳐요", kind: .muted) }
        TimetableBlockBadges(block: block)
      }
      // 바꾼 제목 · 시각 · 장소는 칸에 이미 들어 있다
      // (장소는 아래 장소 줄이 맡는다. 취소한 칸에는 줄이 없어 여기에 남긴다)
      let meta = ActivityTimelineLabels.join([
        block.title, TimetableLabels.momentRange(block.from, block.to),
        block.cancelled ? SchedulePlaces.name(block.place) : nil,
      ])
      if !meta.isEmpty {
        Text(meta)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .strikethrough(block.cancelled)
      }
      if let holiday = block.holiday {
        Text(ActivityTimelineLabels.join(["쉬는 날이지만 그대로 열려요", holiday.name]))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
    }
    .accessibilityElement(children: .combine)
  }

  /// 칸의 장소 한 줄(이름만). 누르면 그 칸의 일정 상세(장소 · 지도 · 지도 앱에서 열기).
  /// 칸 머리는 그 활동의 시간표로 가는 링크라 장소는 따로 누른다
  private func placeRow(_ block: TimetableBlock, place: ActivityPlace) -> some View {
    let name = SchedulePlaces.name(place) ?? ""
    return Button {
      openedStop = Self.stop(block, place: place)
    } label: {
      HStack(spacing: 6) {
        Image(systemName: "mappin")
          .font(.footnote)
          .accessibilityHidden(true)
        Text(name).dearbyText(.caption).lineLimit(1)
        Spacer(minLength: 0)
        DearbyChevron()
      }
      .foregroundStyle(Color(.textSecondary))
      .frame(minHeight: 44)
      .contentShape(.rect)
    }
    .accessibilityLabel("장소 \(name)")
    .accessibilityHint("일정 상세를 열어요")
  }

  private static func stop(_ block: TimetableBlock, place: ActivityPlace) -> ScheduleStop {
    let when = ActivityTimelineLabels.join([
      block.from.map { $0.day.text(.parenthesized, today: .today()) },
      TimetableLabels.momentRange(block.from, block.to),
    ])
    return ScheduleStop(
      id: "\(block.activityId)-\(block.scheduleId ?? "")-\(block.from?.day.isoDate ?? "")",
      title: ActivityLabels.nonEmpty(block.title) ?? block.activityName,
      when: when.isEmpty ? nil : when, place: place, onlineUrl: block.onlineUrl)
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
