import SwiftUI

/// 활동 상세의 고른 트랙 줄 → 선발 과정 → 일정(계약 "선발 단계" · "트랙마다 다른 선발 과정", 웹 docs/flows/activity.md).
/// 지금의 "일정" 묶음 자리에 놓인다. 같은 내용을 두 곳에 두지 않는다: 선발 과정이 앞, 일정에는 활동의 일정만이다.
/// * 선발 과정: 방문자 · 다른 트랙을 둘러보는 지원자는 날짜 목록, 선발 중 · 탈락한 지원자는 접힌 모습(진행 막대 · 상태 한 줄 · 다음 날짜)이고
///   `날짜 보기`로 그 자리에서 펼친다. 확정된 참가자에게는 없다. 트랙을 고르기 전이면 단계 이름만과 `트랙 고르기`
/// * 일정: 제목 줄 오른쪽 아이콘 단추로 달력(`ActivityMonthCalendarView`) · 목록을 바꿔 본다(처음은 프로그램이고 날짜 있는 일정이 있으면 달력). 목록은 `활동` 아래 개강 → 활동 일정(반복은 `정규 일정`) → 수료. 선발 중인 지원자에게는 아래에 캘린더 안내 줄
/// * 바뀐 일정(계약 02 "반복 일정" · "쉬는 날과 보강"): 반복 일정 줄 아래에 앞으로의 회차 예외(`바뀐 일정` · 취소는 줄 긋기),
///   보강으로 표시한 일정은 이름 옆 `보강`, 수료 뒤에 앞으로의 쉬는 날
struct ActivityTimelineSections: View {
  let activity: Activity
  let timeline: ActivityTimeline
  /// 활동의 쉬는 날(따로 받는다. 받기 전이거나 못 받았으면 빈 목록)
  var holidays: [ActivityHoliday] = []
  /// 과제 마감을 달력에 올린다(없으면 일정만)
  var assignments: [ActivityAssignment] = []
  let today: CalendarDay
  let now: Date
  /// 캘린더 파일을 받지 못했을 때(상세가 토스트로 알린다)
  var onFileFailure: (String) -> Void = { _ in }
  /// 트랙 고르기 시트를 연다
  let choose: () -> Void
  /// 일정 카드에서 사용자가 고른 보기(달력 · 목록, 제목 줄 오른쪽 아이콘 단추). 고르기 전(nil)에는 `defaultScheduleView`
  @State private var pickedScheduleView: ScheduleView?
  /// 목록에서 누른 일정(일정 상세 시트)
  @State private var openedStop: ScheduleStop?

  private enum ScheduleView { case calendar, list }

  /// 처음 보기: 프로그램(이벤트가 아님)이고 날짜 있는 일정이 있으면 달력, 아니면 목록(계약 02 "활동의 시간표": 프로그램의 일정은 달력이 기본)
  private var defaultScheduleView: ScheduleView {
    #if DEBUG
      if let forced = DebugFixtures.value("SCHEDULEVIEW") {
        return forced == "calendar" ? .calendar : .list
      }
    #endif
    let hasDates = !ScheduleCalendar.bars(
      schedules: timeline.schedules, assignments: assignments, holidays: holidays, today: today,
      activityPlace: activityPlace
    ).isEmpty
    return activity.program.mode != "EVENT" && hasDates ? .calendar : .list
  }

  private var scheduleView: ScheduleView { pickedScheduleView ?? defaultScheduleView }

  /// 일정이 장소를 적지 않았을 때 물려받는 활동의 장소: 고른 구분으로 해석한 장소. 장소를 덮어쓰는 구분을 아직 고르지 않았으면 모른다
  private var activityPlace: ActivityPlace? {
    let chosen = Set(timeline.trackChoice.trackIds)
    guard ActivityChoices.groupsChanging(activity, .place, chosen: chosen).isEmpty else {
      return nil
    }
    return activity.resolved(chosen).place
  }

  var body: some View {
    let choice = timeline.trackChoice
    let chosen = ActivityTimelineLabels.chosenTrackText(choice)
    let locked = ActivityTimelineLabels.lockedGroupIDs(timeline, activity: activity)
    if choice.required, !chosen.isEmpty {
      Section {
        // 호스트가 다른 트랙의 일정을 가린 구분뿐이면 확정된 참가자는 바꿀 수 없다(서버가 늘 내 트랙으로 계산한다)
        if choice.groups.allSatisfy({ locked.contains($0.id) }) {
          chosenTrackLine(chosen, choice: choice, canChange: false)
        } else {
          Button(action: choose) {
            chosenTrackLine(chosen, choice: choice, canChange: true)
          }
          .buttonStyle(.dearbyPress)
          .accessibilityHint("눌러서 트랙을 바꿔요")
        }
      }
      .listRowInsets(.dearbyRow)
      .listRowSeparator(.hidden, edges: .top)
    }
    if !ActivityTimelineLabels.isConfirmed(timeline.selection) {
      TimelineSelectionSection(
        activity: activity, timeline: timeline, today: today, now: now, choose: choose
      )
      // 트랙을 바꾸면 펼친 것을 접고 처음 모습부터 다시 보인다
      .id(choice.trackIds.joined(separator: ","))
    }
    scheduleSection
  }

  @ViewBuilder
  private var scheduleSection: some View {
    let showsPlace = SchedulePlaces.varies(
      timeline.schedules, activityPlace: activityPlace, today: today)
    let rows = ActivityTimelineLabels.activityRows(
      period: timeline.period, schedules: timeline.schedules, today: today,
      activityPlace: activityPlace, showsPlace: showsPlace)
    let links = timeline.schedules.compactMap { schedule in
      URL.web(schedule.onlineUrl).map { (id: schedule.id, title: schedule.title, url: $0) }
    }
    if !rows.isEmpty {
      DearbyListCard(
        title: "일정",
        trailing: {
          // 같은 일정을 다른 모양으로 보는 전환이라 분할 전환이 아니라 제목 줄 오른쪽 아이콘 단추다(2026-11-18 결정, 웹 · Android와 같다).
          // 44pt 단추가 제목 줄을 키우지 않게 위아래를 당긴다
          HStack(spacing: 0) {
            DearbyViewModeButtons(
              options: [
                .init(value: ScheduleView.calendar, systemImage: "calendar", label: "달력으로 보기"),
                .init(value: ScheduleView.list, systemImage: "list.bullet", label: "목록으로 보기"),
              ], selection: scheduleView
            ) { pickedScheduleView = $0 }
          }
          // 목록 줄 안의 버튼은 `.borderless`여야 줄 전체가 아니라 자기만 눌린다
          .buttonStyle(.borderless)
          .padding(.vertical, -10)
        },
        content: {
          if scheduleView == .calendar {
            ActivityMonthCalendarView(
              activityName: activity.name, schedules: timeline.schedules, assignments: assignments,
              holidays: holidays, activityPlace: activityPlace)
          } else {
            scheduleRows(rows)
          }
          if ActivityTimelineLabels.isSelecting(timeline.selection) {
            // 구독 주소로 이어진다(서버에 따로 부를 것은 없다. 계약 "합격하면 자동으로 추가돼요")
            NavigationLink {
              CalendarSubscriptionView()
            } label: {
              Label("합격하면 일정이 내 캘린더에 자동으로 들어가요", systemImage: "calendar.badge.checkmark")
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
            }
            .accessibilityHint("캘린더 구독을 열어요")
            .listRowSeparator(.hidden)
          }
          // 파일로 받기: 승인이 필요한 활동은 확정된 뒤에만(계약 "파일로 받기도 확정된 뒤에만 됩니다")
          CalendarFileRow(
            activityID: activity.id, activityName: activity.name,
            trackIDs: timeline.trackChoice.trackIds,
            locked: activity.joinMode == .approval
              && !ActivityTimelineLabels.isConfirmed(timeline.selection),
            onFailure: onFileFailure
          )
          .listRowSeparator(.hidden)
          // 내 캘린더와 겹치는지 보기: 지원하기 전에도 쓸 수 있다. 이미 받은 일정으로 비교하고 누를 때만 권한을 묻는다
          CalendarOverlapRow(
            source: {
              CalendarOverlap.Input(
                activityID: activity.id, isEvent: activity.program.mode == "EVENT",
                schedules: timeline.schedules, period: timeline.period, holidays: holidays,
                datesHidden: timeline.datesHidden)
            }, chooseTrack: choose
          )
          .listRowSeparator(.hidden)
          ForEach(links, id: \.id) { link in
            Link(destination: link.url) {
              Label("\(link.title) 온라인 링크", systemImage: "link")
                .dearbyText(.controlLabel)
                .foregroundStyle(Color.accentColor)
            }
          }
        }
      )
      .sheet(item: $openedStop) { ScheduleDetailSheet(stop: $0) }
    } else if timeline.datesHidden, timeline.selection.stages.isEmpty {
      // 선발 단계가 없는 활동에서 트랙을 고르기 전: 일정 카드가 고르기를 맡는다
      DearbyListCard(title: "일정") {
        TrackChoosePrompt(choose: choose)
      }
    }
  }

  /// 목록 모양: `활동` 아래 개강 → 활동 일정 → 수료와 바뀐 일정 · 쉬는 날
  @ViewBuilder
  private func scheduleRows(_ rows: [ActivityTimelineLabels.Row]) -> some View {
    DearbyBadge("활동", kind: .mint)
    let firstRepeat = timeline.schedules.first { $0.repeat != nil }?.id
    ForEach(rows) { row in
      TimelineRowView(row: row) { openedStop = $0 }
      if let schedule = timeline.schedules.first(where: { $0.id == row.id }) {
        exceptionLines(schedule, name: row.title)
        // 쉬는 날은 활동 전체의 것이라 첫 반복 일정 아래에 한 번
        if schedule.id == firstRepeat {
          ForEach(ScheduleChangeLabels.upcoming(holidays, today: today)) { holiday in
            ScheduleChangeLine(holiday: holiday, today: today)
              .padding(.leading, 17)
              .listRowSeparator(.hidden)
          }
        }
      }
    }
  }

  /// 반복 일정 줄 아래의 앞으로의 회차 예외. 많으면 넷까지 보이고 남은 수를 적는다
  @ViewBuilder
  private func exceptionLines(_ schedule: ActivitySchedule, name: String) -> some View {
    let upcoming = ScheduleChangeLabels.upcoming(schedule, today: today)
    ForEach(upcoming.prefix(4), id: \.date) { exception in
      let line = ScheduleChangeLine(
        exception: exception, schedule: schedule, today: today, name: name)
      if exception.cancelled {
        line.padding(.leading, 17).listRowSeparator(.hidden)
      } else {
        Button {
          openedStop = SchedulePlaces.stop(
            schedule, exception: exception, activityPlace: activityPlace, today: today)
        } label: {
          line.contentShape(.rect)
        }
        .buttonStyle(.dearbyPress)
        .accessibilityHint("일정 상세를 열어요")
        .padding(.leading, 17)
        .listRowSeparator(.hidden)
      }
    }
    if upcoming.count > 4 {
      Text("바뀐 일정 \(upcoming.count - 4)개가 더 있어요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .padding(.leading, 17)
        .listRowSeparator(.hidden)
    }
  }
}

/// 선발 과정 카드. 모집 줄도 단계도 없으면 그리지 않는다
private struct TimelineSelectionSection: View {
  let activity: Activity
  let timeline: ActivityTimeline
  let today: CalendarDay
  let now: Date
  let choose: () -> Void
  #if DEBUG
    @State private var isOpen = DebugFixtures.value("EXPAND") != nil
  #else
    @State private var isOpen = false
  #endif

  var body: some View {
    let selection = timeline.selection
    let applicant = ActivityTimelineLabels.isApplicant(selection)
    let rows =
      [
        ActivityTimelineLabels.recruitmentRow(
          activity, applicant: applicant, today: today, now: now)
      ].compactMap(\.self)
      + ActivityTimelineLabels.stageRows(selection, today: today, now: now)
    if !rows.isEmpty {
      DearbyListCard(
        title: "선발 과정",
        trailing: {
          if applicant, !timeline.datesHidden {
            Button(isOpen ? "접기" : "날짜 보기") {
              withAnimation(.snappy(duration: 0.25)) { isOpen.toggle() }
            }
            .dearbyText(.controlLabel)
            .frame(minWidth: 44, minHeight: 44)
            .buttonStyle(.borderless)
            .accessibilityValue(isOpen ? "펼침" : "접힘")
          }
        },
        content: {
          if timeline.datesHidden {
            if !selection.stages.isEmpty {
              Text(selection.stages.map(\.name).joined(separator: " → "))
                .dearbyText(.body)
                .foregroundStyle(Color(.textPrimary))
            }
            TrackChoosePrompt(choose: choose)
          } else if !applicant || isOpen {
            ForEach(rows) { TimelineRowView(row: $0) }
          } else {
            collapsed(selection)
          }
        }
      )
    }
  }

  /// 접힌 모습: 진행 막대(단계가 둘 이상) → 상태 한 줄(굵게) → 다음 날짜와 남은 날
  private func collapsed(_ selection: TimelineSelection) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      if selection.stages.count > 1 {
        SelectionProgressBar(selection: selection)
      }
      VStack(alignment: .leading, spacing: 4) {
        Text(ActivityTimelineLabels.statusText(selection))
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        if let next = ActivityTimelineLabels.nextText(selection, today: today) {
          HStack(spacing: 6) {
            Text(next)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
            if let dday = ActivityTimelineLabels.nextDday(selection, now: now) {
              DearbyBadge(dday)
            }
          }
        }
      }
      .accessibilityElement(children: .combine)
    }
    .padding(.vertical, 4)
  }
}

/// 선발의 가로 진행 막대(웹 `ProgressBar`): 단계마다 같은 너비의 칸과 그 아래 이름. 지난 단계는 청록, 지금 단계는 민트 면에 청록 빗금과 굵은 이름,
/// 남은 단계는 선 색과 흐린 이름, 탈락한 단계는 빨강과 줄 그은 이름. 화면 읽기에는 그림 하나로 읽힌다
struct SelectionProgressBar: View {
  let selection: TimelineSelection

  var body: some View {
    HStack(alignment: .top, spacing: 6) {
      ForEach(selection.stages) { stage in
        VStack(alignment: .leading, spacing: 6) {
          bar(stage.status)
          Text(stage.name)
            .font(.dearby(stage.status == .current ? .controlLabel : .caption))
            .foregroundStyle(nameColor(stage.status))
            .strikethrough(stage.status == .failed)
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isImage)
    .accessibilityLabel(ActivityTimelineLabels.progressLabel(selection))
  }

  @ViewBuilder
  private func bar(_ status: StageStatus?) -> some View {
    let shape = Capsule()
    switch status {
    case .passed: shape.fill(Color(.tealFill)).frame(height: 6)
    case .failed: shape.fill(Color(.danger)).frame(height: 6)
    case .current:
      shape.fill(Color(.tealSoft))
        .overlay { Stripes().fill(Color(.tealFill)) }
        .clipShape(shape)
        .frame(height: 6)
    default: shape.fill(Color(.divider)).frame(height: 6)
    }
  }

  private func nameColor(_ status: StageStatus?) -> Color {
    switch status {
    case .passed, .current: Color(.textPrimary)
    case .failed: Color(.danger)
    default: Color(.textSecondary)
    }
  }
}

/// 지금 단계의 빗금(135도, 굵기 3 · 간격 4). 색만으로 상태를 전하지 않게 무늬를 함께 쓴다
nonisolated private struct Stripes: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    var x = -rect.height
    while x < rect.width + rect.height {
      path.move(to: CGPoint(x: x, y: rect.maxY))
      path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
      path.addLine(to: CGPoint(x: x + rect.height + 3, y: rect.minY))
      path.addLine(to: CGPoint(x: x + 3, y: rect.maxY))
      path.closeSubpath()
      x += 7
    }
    return path
  }
}

/// 타임라인 한 줄: 청록 점 · 이름(본문) · 그 아래 날짜 글(보조)과 남은 날 배지. 탈락 뒤의 단계는 흐리게
private struct TimelineRowView: View {
  let row: ActivityTimelineLabels.Row
  /// 일정 줄을 눌렀을 때(일정 상세 시트). 누를 수 없는 줄(개강 · 수료 · 선발 단계)은 nil
  var open: ((ScheduleStop) -> Void)?

  var body: some View {
    if let stop = row.stop, let open {
      Button {
        open(stop)
      } label: {
        content(opens: true)
      }
      .buttonStyle(.dearbyPress)
      .accessibilityHint("일정 상세를 열어요")
    } else {
      content(opens: false)
    }
  }

  private func content(opens: Bool) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Circle()
        .fill(Color.accentColor)
        .frame(width: 7, height: 7)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          Text(row.title).dearbyText(.body).foregroundStyle(Color(.textPrimary))
          if let badge = row.badge { DearbyBadge(badge, kind: .mint) }
        }
        if !row.when.isEmpty || row.dday != nil {
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            if !row.when.isEmpty {
              Text(row.when).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
            }
            if let dday = row.dday { DearbyBadge(dday) }
          }
        }
      }
      if opens {
        Spacer(minLength: 0)
        DearbyChevron()
      }
    }
    .opacity(row.dim ? 0.45 : 1)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
  }
}

/// 트랙을 고르기 전의 안내와 고르기 단추
private struct TrackChoosePrompt: View {
  let choose: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text("트랙을 고르면 일정을 볼 수 있어요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
      Button("트랙 고르기", action: choose)
        .buttonStyle(.dearby(.mint, size: .small))
    }
    .listRowSeparator(.hidden)
  }
}

/// 묶음 머리(17/600)와 오른쪽 단추 자리
private struct TimelineSectionHeader<Trailing: View>: View {
  let title: String
  @ViewBuilder var trailing: Trailing

  var body: some View {
    HStack(alignment: .firstTextBaseline) {
      Text(title)
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: 8)
      trailing
    }
    .textCase(nil)
  }
}

extension TimelineSectionHeader where Trailing == EmptyView {
  init(title: String) {
    self.init(title: title) { EmptyView() }
  }
}

extension ActivityTimelineSections {
  /// 고른 트랙 줄: 트랙 이름 · `내 트랙` · `바꾸기 ›`. 바꿀 수 없으면 `바꾸기` 대신 `다른 트랙은 가려져 있어요`
  fileprivate func chosenTrackLine(_ chosen: String, choice: TrackChoice, canChange: Bool)
    -> some View
  {
    HStack(spacing: 10) {
      Image(systemName: "square.3.layers.3d")
        .foregroundStyle(Color.accentColor)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(chosen)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        if !canChange {
          Text("호스트가 다른 트랙의 일정을 가렸어요")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if choice.mine, choice.myTrackIds != nil {
        DearbyBadge("내 트랙", kind: .mint)
      }
      if canChange {
        HStack(spacing: 2) {
          Text("바꾸기")
          DearbyChevron()
        }
        .dearbyText(.controlLabel)
        .foregroundStyle(Color(.textSecondary))
      }
    }
    .frame(minHeight: 44)
    .contentShape(.rect)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("트랙 \(chosen)")
  }
}
