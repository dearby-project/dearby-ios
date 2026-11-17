import SwiftUI

/// 챕터와 과제(계약 02 "챕터와 과제", 서버 assignment.md, 시안 Curriculum · CurriculumPast): 활동 상세의 `커리큘럼`(챕터가 없으면 `과제`) 묶음.
/// 맨 위 `지금 할 일`(지금 챕터의 가장 가까운 마감과 몇 개를 냈는지) → 챕터마다 펼치는 줄. 지금 챕터만 처음에 펼치고 지난 챕터는 접는다.
/// 펼친 챕터는 속한 일정과, 마감이 같은 과제를 한 덩어리(`과제 n개 마감`)로 묶은 과제 줄(상태 · 남은 날)이다. 과제를 누르면 과제 시트.
/// 챕터에 들지 않은 과제는 끝의 `챕터 밖의 과제`에 둔다. 과제는 확정된 참가자에게만 보인다
struct CurriculumSection: View {
  let store: CurriculumStore
  let schedules: [ActivitySchedule]
  let open: (ActivityAssignment) -> Void
  @State private var expanded: Set<String> = []
  @State private var didExpandCurrent = false

  private static let looseID = "loose"

  var body: some View {
    let today = CalendarDay.today()
    let current = store.currentChapterID(today: today)
    let loose = store.assignments.filter { $0.chapterId == nil }
    Section {
      if let todo = todoLine(current: current) {
        VStack(alignment: .leading, spacing: 4) {
          Text("지금 할 일")
            .dearbyText(.controlLabel)
            .foregroundStyle(Color(.mintForeground))
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(todo.text)
              .dearbyText(.innerTitle)
              .foregroundStyle(Color(.textPrimary))
            if let dday = todo.dday { DearbyBadge(dday) }
          }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tealSoft), in: .rect(cornerRadius: DearbyRadius.control))
        .accessibilityElement(children: .combine)
        .listRowSeparator(.hidden)
      }
      ForEach(store.chapters) { chapter in
        chapterRow(
          id: chapter.id, name: chapter.name, isCurrent: chapter.id == current,
          summary: summary(chapter, isCurrent: chapter.id == current, today: today),
          scheduleIDs: chapter.scheduleIds,
          assignments: store.assignments.filter { $0.chapterId == chapter.id }, today: today)
      }
      if !loose.isEmpty {
        chapterRow(
          id: Self.looseID, name: "챕터 밖의 과제", isCurrent: false,
          summary: "과제 \(loose.count)개", scheduleIDs: [], assignments: loose, today: today)
      }
    } header: {
      // 웹과 같은 제목: 챕터가 있으면 `커리큘럼`, 과제만 있으면 `과제`
      Text(store.chapters.isEmpty ? "과제" : "커리큘럼")
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .textCase(nil)
        .accessibilityAddTraits(.isHeader)
    }
    .listRowInsets(.dearbyRow)
    .onAppear {
      guard !didExpandCurrent else { return }
      didExpandCurrent = true
      if let current { expanded.insert(current) }
    }
  }

  // MARK: 챕터

  @ViewBuilder
  private func chapterRow(
    id: String, name: String, isCurrent: Bool, summary: String?, scheduleIDs: [String],
    assignments: [ActivityAssignment], today: CalendarDay
  ) -> some View {
    let isOpen = expanded.contains(id)
    Button {
      withAnimation(.snappy(duration: 0.25)) {
        if isOpen { expanded.remove(id) } else { expanded.insert(id) }
      }
    } label: {
      HStack(spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Text(name)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .multilineTextAlignment(.leading)
          if let summary {
            Text(summary).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if isCurrent { DearbyBadge("지금", kind: .mint) }
        Image(systemName: "chevron.down")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
          .rotationEffect(.degrees(isOpen ? 0 : -90))
          .accessibilityHidden(true)
      }
      .frame(minHeight: 44)
      .contentShape(.rect)
    }
    .buttonStyle(.dearbyPress)
    .accessibilityValue(isOpen ? "펼침" : "접힘")
    if isOpen {
      let chapterSchedules = schedules.filter { scheduleIDs.contains($0.id) }
      ForEach(chapterSchedules) { schedule in
        scheduleRow(schedule, today: today)
      }
      ForEach(dueGroups(assignments)) { group in
        dueHeader(group, today: today)
        ForEach(group.items) { assignment in
          assignmentRow(assignment)
        }
      }
    }
  }

  private func scheduleRow(_ schedule: ActivitySchedule, today: CalendarDay) -> some View {
    let ended = (schedule.to ?? schedule.from).map {
      $0.day.date(at: $0.time ?? .endOfDay) < .now
    }
    let when = ActivityTimelineLabels.join([
      ActivityLabels.scheduleWhen(schedule, today: today), ended == true ? "끝났어요" : nil,
    ])
    return HStack(alignment: .firstTextBaseline, spacing: 10) {
      Circle().fill(Color.accentColor).frame(width: 7, height: 7).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(schedule.title).dearbyText(.body).foregroundStyle(Color(.textPrimary))
        if !when.isEmpty {
          Text(when).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
        }
      }
    }
    .padding(.leading, 12)
    .accessibilityElement(children: .combine)
  }

  private struct DueGroup: Identifiable {
    let id: String
    let items: [ActivityAssignment]
  }

  /// 마감이 같은 과제를 한 덩어리로(계약 "과제 4개 마감")
  private func dueGroups(_ items: [ActivityAssignment]) -> [DueGroup] {
    var groups: [DueGroup] = []
    for item in items.sorted(by: { $0.dueDate < $1.dueDate }) {
      let key = "\(item.dueDate.timeIntervalSince1970)"
      if let last = groups.last, last.id == key {
        groups[groups.count - 1] = DueGroup(id: key, items: last.items + [item])
      } else {
        groups.append(DueGroup(id: key, items: [item]))
      }
    }
    return groups
  }

  private func dueHeader(_ group: DueGroup, today: CalendarDay) -> some View {
    let first = group.items[0]
    let done = group.items.count { AssignmentLabels.isDone($0.status) }
    let title = group.items.count > 1 ? "과제 \(group.items.count)개 마감" : "과제 마감"
    return HStack(alignment: .firstTextBaseline, spacing: 6) {
      VStack(alignment: .leading, spacing: 2) {
        Text(title).dearbyText(.controlLabel).foregroundStyle(Color(.textPrimary))
        Text(
          ActivityTimelineLabels.join([
            AssignmentLabels.dueText(first, today: today), done > 0 ? "\(done)개 냈어요" : nil,
          ])
        )
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if done < group.items.count, let dday = AssignmentLabels.dday(first) { DearbyBadge(dday) }
    }
    .padding(.leading, 12)
    .accessibilityElement(children: .combine)
    .listRowSeparator(.hidden, edges: .bottom)
  }

  private func assignmentRow(_ assignment: ActivityAssignment) -> some View {
    Button {
      open(assignment)
    } label: {
      HStack(spacing: 8) {
        Text(assignment.title)
          .dearbyText(.body)
          .foregroundStyle(Color(.textPrimary))
          .frame(maxWidth: .infinity, alignment: .leading)
        if let status = AssignmentLabels.statusText(assignment.status) {
          DearbyBadge(status, kind: AssignmentLabels.isDone(assignment.status) ? .mint : .muted)
        }
        DearbyChevron()
      }
      .frame(minHeight: 44)
      .padding(.leading, 24)
      .contentShape(.rect)
    }
    .buttonStyle(.dearbyPress)
    .accessibilityHint("과제를 열어요")
  }

  // MARK: 글

  /// 챕터 줄의 보조 글: 지난 챕터는 `과제 n개 냈어요`, 앞으로의 챕터는 시작 날짜, 지금 챕터는 기간
  private func summary(_ chapter: ActivityChapter, isCurrent: Bool, today: CalendarDay) -> String? {
    let items = store.assignments.filter { $0.chapterId == chapter.id }
    guard let from = chapter.period.from?.day else {
      return items.isEmpty ? nil : "과제 \(items.count)개"
    }
    let to = chapter.period.to?.day ?? from
    if to.days(until: today) > 0 {
      let done = items.count { AssignmentLabels.isDone($0.status) }
      return items.isEmpty ? "끝났어요" : "과제 \(done)개 냈어요"
    }
    if isCurrent || from.days(until: today) >= 0 {
      return "\(from.text(.parenthesized, today: today)) ~ \(to.text(.parenthesized, today: today))"
    }
    return from.text(.parenthesized, today: today)
  }

  /// 지금 할 일: 지금 챕터에서 아직 내지 않은 과제의 가장 가까운 마감과 몇 개를 냈는지(`3주차 · 트랜잭션 과제 3개 중 1개를 냈어요`)
  private func todoLine(current: String?) -> (text: String, dday: String?)? {
    guard let current, let chapter = store.chapters.first(where: { $0.id == current }) else {
      return nil
    }
    let items = store.assignments.filter { $0.chapterId == current }
    guard !items.isEmpty else { return nil }
    let done = items.count { AssignmentLabels.isDone($0.status) }
    let next = items.filter { $0.status == "NOT_SUBMITTED" }.min { $0.dueDate < $1.dueDate }
    return (
      "\(chapter.name) 과제 \(items.count)개 중 \(done)개를 냈어요",
      next.flatMap { AssignmentLabels.dday($0) }
    )
  }
}
