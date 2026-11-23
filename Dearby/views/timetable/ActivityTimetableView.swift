import SwiftUI

/// 활동 상세 · 홈의 오늘 카드에서 여는 활동 시간표로 가는 값
struct ActivityTimetableDestination: Hashable {
  let activityID: String
  /// 처음 보일 보기. nil이면 확정된 참가자가 하나라도 담았을 때 "내 일정", 아니면 "전체"(계약). false면 "내 일정"(확정된 참가자일 때)
  var startsWithAll: Bool?
  /// 여러 날이면 오늘의 쪽을 먼저 연다(잠금 화면의 진행 중 표시를 눌렀을 때)
  var opensToday = false
}

/// 활동 시간표(서버 timetable.md, 계약 02 "활동의 시간표", 시안 Grid · Mine):
/// * `전체`(고르는 화면): 호스트의 기본 보기(`view`)로 격자 또는 목록. 격자는 일간 타임라인이고 트랙 머리와 시간 열이 고정된다.
///   칸을 누르면 항목 시트에서 담기 · 빼기(같은 시간대에서는 하나만 담아 겹치던 담은 항목은 저절로 빠지고 `되돌리기`, 공통 · 내 트랙 항목과 겹치면 `겹쳐요`)
/// * `내 일정`(확정된 참가자만): 타임라인(`TimetableMineList`). 공통 · 내 구분 · 담은 항목과 고를 것이 남은 시간대(`아직 고르지 않았어요 · 고르기`, 제목 없이). 고르기를 누르면 전체의 그 시간으로
/// * 여러 날 · 여러 일정이면 위의 칩으로 그날을 고른다
/// * 반복 일정의 앞으로의 회차 예외(바뀐 일정 · 취소)나 쉬는 날이 있으면 위에 `바뀐 일정 · 쉬는 날 보기` 줄이 있고 누르면 그 목록 시트
///   (시간표는 묶음에 한 번 적어 모든 회차에 같으므로 회차마다 다른 것은 이 목록으로 알린다)
struct ActivityTimetableView: View {
  @Environment(SessionStore.self) private var session
  @State private var store: ActivityTimetableStore
  @State private var changes = ScheduleChangesStore()
  #if DEBUG
    @State private var showsChanges = DebugFixtures.value("CHANGES") == "open"
  #else
    @State private var showsChanges = false
  #endif
  @State private var mode: Mode?
  #if DEBUG
    @State private var layout: Layout? = DebugFixtures.value("LAYOUT") == "list" ? .list : nil
  #else
    @State private var layout: Layout?
  #endif
  @State private var pageIndex = 0
  @State private var scrollTarget: Int?
  @State private var opened: TimetableItem?
  @State private var toast: ToastMessage?
  private let startsWithAll: Bool?
  private let opensToday: Bool

  enum Mode: Hashable { case mine, all }
  enum Layout: Hashable { case grid, list }

  init(destination: ActivityTimetableDestination) {
    _store = State(initialValue: ActivityTimetableStore(activityID: destination.activityID))
    startsWithAll = destination.startsWithAll
    opensToday = destination.opensToday
  }

  var body: some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("시간표")
      .toolbarVisibility(.hidden, for: .tabBar)
      .dearbyToast($toast)
      .toolbar {
        // 내용은 같고 모양만 바뀌는 격자 · 목록 전환은 제목 줄 오른쪽 아이콘 단추다(2026-11-18 결정)
        if let layout = layoutChoice {
          DearbyViewModeToolbar(
            options: [
              .init(value: Layout.grid, systemImage: "square.grid.3x3", label: "격자로 보기"),
              .init(value: Layout.list, systemImage: "list.bullet", label: "목록으로 보기"),
            ], selection: layout
          ) { self.layout = $0 }
        }
      }
      .task(id: session.userID) {
        async let changed: Void = changes.load(
          [.init(activityID: store.activityID)], using: session)
        await store.load(using: session)
        if opensToday, let timetable = store.timetable {
          let today = CalendarDay.today()
          if let index = Self.pages(timetable).firstIndex(where: { page in
            page.items.contains { $0.startAt?.day == today }
          }) {
            pageIndex = index
          }
        }
        await changed
      }
      .sheet(isPresented: $showsChanges) {
        ScheduleChangesSheet(changes: changes.byActivity[store.activityID], today: .today())
      }
      .sheet(item: $opened) { item in
        TimetableItemSheet(
          item: currentItem(item), groups: store.activity?.trackGroups ?? [],
          canPick: store.timetable?.participant == true,
          isBusy: store.busyItemID == item.id
        ) { picked in
          Task { await pick(picked, item: item) }
        }
      }
  }

  @ViewBuilder
  private var content: some View {
    switch store.status {
    case .loading:
      ProgressView()
    case .notFound:
      ContentUnavailableView("찾을 수 없는 활동이에요", systemImage: "questionmark.folder")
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
      if let timetable = store.timetable, store.hasItems {
        loaded(timetable)
      } else {
        ContentUnavailableView("아직 시간표가 없어요", systemImage: "calendar")
      }
    }
  }

  // MARK: 보기

  private static func hasChanges(_ changes: ScheduleChangesStore.Changes?) -> Bool {
    guard let changes else { return false }
    let today = CalendarDay.today()
    let schedules = changes.schedules ?? []
    let repeats = schedules.contains { $0.repeat != nil }
    return schedules.contains { !ScheduleChangeLabels.upcoming($0, today: today).isEmpty }
      || (repeats && !ScheduleChangeLabels.upcoming(changes.holidays, today: today).isEmpty)
  }

  /// 전체 보기에서 격자도 될 수 있을 때만 격자 · 목록 전환이 있고, 그때의 지금 모양
  private var layoutChoice: Layout? {
    guard store.status == .loaded, store.hasItems, let timetable = store.timetable,
      currentMode(timetable) == .all, let page = currentPage(Self.pages(timetable)),
      TimetableLabels.gridGroup(store.activity?.trackGroups ?? [], items: page.items) != nil
    else { return nil }
    return currentLayout(timetable, canGrid: true)
  }

  private func currentPage(_ pages: [Page]) -> Page? {
    pages.indices.contains(pageIndex) ? pages[pageIndex] : pages.first
  }

  private func loaded(_ timetable: ActivityTimetable) -> some View {
    let mode = currentMode(timetable)
    let pages = Self.pages(timetable)
    let page = currentPage(pages)
    let groups = store.activity?.trackGroups ?? []
    let gridGroup = page.flatMap { TimetableLabels.gridGroup(groups, items: $0.items) }
    let layout = currentLayout(timetable, canGrid: gridGroup != nil)
    return VStack(spacing: 0) {
      VStack(alignment: .leading, spacing: 12) {
        if let name = store.activity?.name {
          Text(name)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        if Self.hasChanges(changes.byActivity[store.activityID]) {
          Button {
            showsChanges = true
          } label: {
            HStack(spacing: 6) {
              Label("바뀐 일정 · 쉬는 날 보기", systemImage: "arrow.triangle.2.circlepath")
                .dearbyText(.controlLabel)
                .foregroundStyle(Color.accentColor)
              DearbyChevron()
            }
            .frame(minHeight: 44)
            .contentShape(.rect)
          }
          .buttonStyle(.dearbyPress)
        }
        // 내 캘린더와 겹치는지 보기: 활동의 일정(전체 시간)을 눌렀을 때 받아 와 비교한다
        CalendarOverlapRow(source: {
          await CalendarOverlapSource.load(activityID: store.activityID, using: session)
        })
        if timetable.participant {
          DearbySegmentedControl(
            values: [Mode.mine, Mode.all],
            selection: Binding(get: { mode }, set: { self.mode = $0 })
          ) { Text($0 == .mine ? "내 일정" : "전체") }
        }
        if mode == .all {
          if pages.count > 1 { pageChips(pages) }
        } else {
          Text("공통 항목과 내 트랙 · 내가 담은 항목만 보여요.")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 12)
      if mode == .mine {
        TimetableMineList(
          blocks: store.mine?.blocks ?? [], groups: groups, open: { opened = $0 }
        ) { block, entry in
          choose(block: block, entry: entry, pages: pages)
        }
      } else if let page {
        if layout == .grid, let gridGroup {
          TimetableGridView(
            items: page.items, group: gridGroup, scrollTarget: scrollTarget
          ) { opened = $0 }
        } else {
          TimetableAllList(
            items: page.items, groups: groups, canPick: timetable.participant,
            busyItemID: store.busyItemID, scrollTarget: scrollTarget,
            open: { opened = $0 },
            setPicked: { item, picked in Task { await pick(picked, item: item) } })
        }
      }
    }
  }

  private func pageChips(_ pages: [Page]) -> some View {
    ScrollView(.horizontal) {
      HStack(spacing: 6) {
        ForEach(pages.indices, id: \.self) { index in
          Button(pages[index].label) {
            pageIndex = index
            scrollTarget = nil
          }
          .buttonStyle(.dearby(index == pageIndex ? .primary : .outline, size: .small))
          .accessibilityAddTraits(index == pageIndex ? .isSelected : [])
        }
      }
    }
    .scrollIndicators(.hidden)
  }

  private func currentMode(_ timetable: ActivityTimetable) -> Mode {
    guard timetable.participant else { return .all }
    if let mode { return mode }
    if let startsWithAll { return startsWithAll ? .all : .mine }
    return timetable.pickedCount > 0 ? .mine : .all
  }

  private func currentLayout(_ timetable: ActivityTimetable, canGrid: Bool) -> Layout {
    guard canGrid else { return .list }
    return layout ?? (timetable.view == "GRID" ? .grid : .list)
  }

  /// 내 일정의 "고르기": 전체의 그 시간으로 간다
  private func choose(block: TimetableBlock, entry: TimetableEntry, pages: [Page]) {
    guard let start = entry.start else { return }
    if let index = pages.firstIndex(where: {
      $0.scheduleID == block.scheduleId && $0.day == start.day
    }) {
      pageIndex = index
    }
    mode = .all
    scrollTarget = start.minutes
  }

  private func currentItem(_ item: TimetableItem) -> TimetableItem {
    store.timetable?.sections.lazy.flatMap(\.items).first { $0.id == item.id } ?? item
  }

  private func pick(_ picked: Bool, item: TimetableItem) async {
    do {
      let outcome = try await store.setPicked(picked, itemID: item.id, using: session)
      if !picked {
        toast = ToastMessage("내 일정에서 뺐어요")
      } else if outcome.replacedIDs.isEmpty {
        toast = ToastMessage(outcome.overlaps ? "담았어요. 내 다른 일정과 시간이 겹쳐요" : "내 일정에 담았어요")
      } else {
        // 같은 시간대의 항목을 대신 뺐다: 되돌리기가 보이도록 항목 시트를 닫는다
        opened = nil
        let replacedIDs = outcome.replacedIDs
        toast = ToastMessage(
          Self.replacedText(titles: outcome.replacedTitles, overlaps: outcome.overlaps),
          action: .init(label: "되돌리기") {
            Task { await undoReplace(newItemID: item.id, restoring: replacedIDs) }
          })
      }
    } catch {
      toast = .failure(ActivityTimetableStore.pickFailureMessage(for: error))
    }
  }

  /// `되돌리기`: 새로 담은 항목을 빼고 대신 빠졌던 항목을 다시 담는다(서버가 한 번에 한다)
  private func undoReplace(newItemID: String, restoring replacedIDs: [String]) async {
    do {
      try await store.undoReplace(newItemID: newItemID, restoring: replacedIDs, using: session)
      toast = ToastMessage("되돌렸어요")
    } catch {
      toast = .failure("되돌리지 못했어요. 다시 시도해 주세요")
    }
  }

  /// `○○ 대신 담았어요`(여럿이면 `○○ 외 n개 대신 담았어요`). 공통 · 내 트랙 항목과도 겹치면 뒤에 `내 다른 일정과도 시간이 겹쳐요`
  static func replacedText(titles: [String], overlaps: Bool) -> String {
    let first = titles.first.map { $0.count > 20 ? "\($0.prefix(20))…" : $0 } ?? "다른 항목"
    let head = titles.count > 1 ? "\(first) 외 \(titles.count - 1)개" : first
    return "\(head) 대신 담았어요" + (overlaps ? ". 내 다른 일정과도 시간이 겹쳐요" : "")
  }

  // MARK: 쪽(일정 · 날)

  struct Page: Hashable {
    let scheduleID: String?
    let day: Int
    let label: String
    let items: [TimetableItem]
  }

  /// 전체 시간마다, 그 안에서 며칠째마다 한 쪽. 이름은 그날의 날짜(모르면 `n일째`), 일정이 여럿이면 앞에 일정 제목
  static func pages(_ timetable: ActivityTimetable) -> [Page] {
    let today = CalendarDay.today()
    let manySections = timetable.sections.count(where: { !$0.items.isEmpty }) > 1
    return timetable.sections.flatMap { section -> [Page] in
      let days = Array(Set(section.items.map(\.start.day))).sorted()
      return days.map { day in
        let items = section.items.filter { $0.start.day == day }
        let date =
          items.compactMap(\.startAt).first?.day.text(.parenthesized, today: today)
          ?? "\(day + 1)일째"
        let label = manySections ? "\(section.title ?? "전체") · \(date)" : date
        return Page(scheduleID: section.scheduleId, day: day, label: label, items: items)
      }
    }
  }
}

// MARK: 전체 · 목록

/// 전체의 목록 모양(1세대 "행사 일정"처럼 점을 잇는 선): 항목마다 한 줄. 왼쪽 시간, 가운데 점, 오른쪽 제목과 트랙 알약 · 발표자.
/// 쉬는 시간은 옅은 제목 + 속 빈 점, 담은 항목은 체크 든 점. 확정된 참가자는 골라 담는 줄 오른쪽 끝 `담기` · `담음`
struct TimetableAllList: View {
  let items: [TimetableItem]
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  let canPick: Bool
  let busyItemID: String?
  var scrollTarget: Int?
  let open: (TimetableItem) -> Void
  let setPicked: (TimetableItem, Bool) -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let sorted = items.enumerated().sorted {
      ($0.element.start.minutes, $0.offset) < ($1.element.start.minutes, $1.offset)
    }.map(\.element)
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 0) {
          ForEach(sorted.indices, id: \.self) { index in
            let item = sorted[index]
            row(item, isFirst: index == 0, isLast: index == sorted.count - 1)
              .id(item.id)
          }
        }
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.vertical, 8)
      }
      .onChange(of: scrollTarget, initial: true) { _, target in
        guard let target, let first = sorted.first(where: { $0.start.minutes >= target }) else {
          return
        }
        Task {
          await Task.yield()
          // 열자마자 일어나는 자동 스크롤이라 동작 줄이기에서는 움직임 없이 바로 간다
          withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo(first.id, anchor: .top) }
        }
      }
    }
  }

  private func row(_ item: TimetableItem, isFirst: Bool, isLast: Bool) -> some View {
    let speakers = ActivityTimelineLabels.join([
      item.speakers.isEmpty ? nil : item.speakers.map(\.name).joined(separator: ", "),
      ActivityLabels.nonEmpty(item.place?.name),
    ])
    let time = TimetableLabels.dashRange(item.start, item.end)
    let meta = TimetableLabels.meta(item, groups: groups)
    let parts: [String?] = [
      item.isBreak ? "쉬는 시간, \(item.title)" : item.title, time, meta,
      item.picked ? "담음" : nil,
    ]
    // swift-format-ignore: OnlyOneTrailingClosureArgument
    return TimetableDotRow(
      time: time, dot: item.isBreak ? .hollow : item.picked ? .picked : .plain,
      isFirst: isFirst, isLast: isLast,
      action: { open(item) },
      spoken: parts.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: ", ")
    ) {
      Text(item.isBreak ? "쉬는 시간 · \(item.title)" : item.title)
        .dearbyText(.innerTitle)
        .foregroundStyle(Color(item.isBreak ? .textSecondary : .textPrimary))
        .multilineTextAlignment(.leading)
      if !item.isBreak {
        TimetableItemCaption(item: item, groups: groups, text: speakers)
      }
    } trailing: {
      if canPick, item.pickable {
        Button {
          setPicked(item, !item.picked)
        } label: {
          // 시간표에 담는 표시는 체크 모양이다(찜은 북마크라 겹치지 않게, 2026-11-17 결정)
          Label(
            item.picked ? "담음" : "담기",
            systemImage: item.picked ? "checkmark.circle.fill" : "checkmark.circle")
        }
        .buttonStyle(.dearby(item.picked ? .primary : .mint, size: .small))
        .disabled(busyItemID == item.id)
        .padding(.top, 4)
        .accessibilityLabel(item.picked ? "\(item.title) 담음, 누르면 빼요" : "\(item.title) 담기")
      }
    }
  }
}

// MARK: 내 일정

/// 내 시간표(주간)의 내 일정 줄. 활동 시간표의 `내 일정`은 타임라인(`TimetableMineList`)이다
struct TimetableEntryRow: View {
  let entry: TimetableEntry
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  let choose: () -> Void
  @ScaledMetric(relativeTo: .caption) private var timeWidth: CGFloat = 48

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Text(entry.start?.time.text ?? "")
        Text(entry.end?.time.text ?? "").foregroundStyle(Color(.textSecondary))
      }
      .dearbyText(.caption)
      .monospacedDigit()
      .foregroundStyle(Color(.textPrimary))
      .frame(width: timeWidth, alignment: .leading)
      if entry.isChoice {
        Button(action: choose) {
          HStack(spacing: 4) {
            Text("\(TimetableLabels.choiceText(entry.count)) · 고르기")
              .dearbyText(.innerTitle)
          }
          .foregroundStyle(Color.accentColor)
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(.rect)
        }
        .buttonStyle(.dearbyPress)
        .accessibilityHint("전체 시간표의 그 시간으로 가요")
      } else if let item = entry.item {
        VStack(alignment: .leading, spacing: 3) {
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(item.isBreak ? "쉬는 시간 · \(item.title)" : item.title)
              .dearbyText(item.isBreak ? .caption : .innerTitle)
              .foregroundStyle(Color(item.isBreak ? .textSecondary : .textPrimary))
            if entry.overlapping == true {
              DearbyBadge("겹쳐요", kind: .muted)
            }
          }
          let meta = TimetableLabels.meta(item, groups: groups)
          if !item.isBreak, !meta.isEmpty {
            Text(meta).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
      }
    }
  }
}

/// 한 활동의 앞으로의 바뀐 일정 · 취소된 일정 · 쉬는 날 목록
private struct ScheduleChangesSheet: View {
  let changes: ScheduleChangesStore.Changes?
  let today: CalendarDay
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List {
        Group {
          if let changes {
            ForEach((changes.schedules ?? []).filter { $0.repeat != nil }) { schedule in
              let upcoming = ScheduleChangeLabels.upcoming(schedule, today: today)
              if !upcoming.isEmpty {
                Section {
                  ForEach(upcoming, id: \.date) { exception in
                    ScheduleChangeLine(exception: exception, schedule: schedule, today: today)
                  }
                } header: {
                  DearbyListCaption(schedule.title)
                }
              }
            }
            let holidays = ScheduleChangeLabels.upcoming(changes.holidays, today: today)
            if !holidays.isEmpty, (changes.schedules ?? []).contains(where: { $0.repeat != nil }) {
              Section {
                ForEach(holidays) { ScheduleChangeLine(holiday: $0, today: today) }
              } header: {
                DearbyListCaption(ScheduleChangeLabels.holiday)
              }
            }
          }
        }
        .dearbyRowSurface()
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .background(Color(.screenBackground))
      .navigationTitle("바뀐 일정")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button {
            dismiss()
          } label: {
            DearbyToolbarLabel("닫기")
          }
        }
      }
    }
    .presentationDetents([.medium, .large])
  }
}
