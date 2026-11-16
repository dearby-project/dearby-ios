import SwiftUI

/// 홈 맨 위의 오늘(계약 02 "홈의 오늘과 내 활동", 서버 timetable.md "오늘 카드", 시안 MyApps): 빠른 단추 `오늘 시간표`(진행 중인 칸이 있으면 LIVE 점)와
/// 오늘 걸친 칸의 카드(둘까지). 카드는 활동 이름 · 시각 · 장소, 진행 중이면 `LIVE`, `지금` · `다음` 줄이다.
/// 고를 것이 남은 시간대는 제목 없이 `고를 항목 n개 · 고르기`이고 누르면 그 활동의 전체 시간표. 오늘 카드가 없으면 단추도 카드도 없다.
/// 오늘 칸을 "이 일정만" 고쳤으면 카드에 `바뀐 일정`, 보강이면 `보강`, 오늘 취소된 회차와 쉬는 날은 카드 아래 줄로 알린다
/// (그 칸은 오늘 응답에 오지 않는다). 카드가 없어도 취소 · 쉬는 날이 있으면 이 묶음이 보인다
struct TodayTimetableSection: View {
  let cards: [TodayTimetableCard]
  var changes: ScheduleChangesStore?
  var cancelled: [ScheduleChangesStore.Cancellation] = []
  var holidays: [ScheduleChangesStore.HolidayMark] = []
  /// 내 시간표를 연다(목록 줄 안의 `NavigationLink`는 단추 모양을 받지 않아 단추로 두고 홈이 push한다)
  let openMyTimetable: () -> Void

  var body: some View {
    let isLive = cards.contains(where: \.isLive)
    Section {
      Button(action: openMyTimetable) {
        HStack(spacing: 6) {
          if isLive {
            Circle().fill(Color(.danger)).frame(width: 7, height: 7).accessibilityHidden(true)
          }
          Label("오늘 시간표", systemImage: "calendar.day.timeline.left")
        }
      }
      .buttonStyle(.dearby(.mint, size: .small))
      .accessibilityValue(isLive ? "진행 중" : "")
      .listRowInsets(.dearbyRow)
      .listRowSeparator(.hidden)
      VStack(alignment: .leading, spacing: 4) {
        Text("오늘")
          .dearbyText(.section)
          .foregroundStyle(Color(.textPrimary))
          .accessibilityAddTraits(.isHeader)
        Text(CalendarDay.today().text(.full, today: .today()))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .listRowInsets(.dearbyRow)
      .listRowSeparator(.hidden)
      ForEach(Array(cards.prefix(2).enumerated()), id: \.offset) { _, card in
        TodayTimetableCardView(
          card: card,
          change: changes?.change(
            activityID: card.block.activityId, scheduleID: card.block.scheduleId,
            on: card.block.from?.day),
          isMakeup: changes?.isMakeup(
            activityID: card.block.activityId, scheduleID: card.block.scheduleId) ?? false
        )
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
      }
      ForEach(holidays) { mark in
        ScheduleChangeLine(
          holiday: mark.holiday, today: .today(), activityName: mark.activityName
        )
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
      }
      ForEach(cancelled) { item in
        NavigationLink(value: ActivityDestination(id: item.activityID)) {
          ScheduleChangeLine(
            exception: item.exception, schedule: item.schedule, today: .today(),
            activityName: item.activityName)
        }
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
      }
      if cards.count > 2 {
        Button("오늘 일정 \(cards.count - 2)개 더 보기", action: openMyTimetable)
          .buttonStyle(.dearby(.mint, size: .small))
          .frame(maxWidth: .infinity)
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
      }
    }
  }
}

private struct TodayTimetableCardView: View {
  let card: TodayTimetableCard
  /// 오늘 칸을 "이 일정만" 고쳤으면 그 예외
  var change: ScheduleException?
  var isMakeup = false

  var body: some View {
    let block = card.block
    VStack(alignment: .leading, spacing: 12) {
      NavigationLink(value: ActivityTimetableDestination(activityID: block.activityId)) {
        HStack(alignment: .top, spacing: 8) {
          VStack(alignment: .leading, spacing: 3) {
            Text(block.activityName)
              .dearbyText(.headline)
              .foregroundStyle(Color(.textPrimary))
              .multilineTextAlignment(.leading)
            // 바꾼 제목 · 장소는 오늘 응답에 없어 회차 예외의 값으로 덮는다(바꾼 시각은 응답에 들어 있다)
            let meta = ActivityTimelineLabels.join([
              ActivityLabels.nonEmpty(change?.title) ?? block.title,
              TimetableLabels.momentRange(block.from, block.to),
              ActivityLabels.placeLine(change?.place ?? block.place),
            ])
            if !meta.isEmpty {
              Text(meta).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
            }
            if change != nil {
              DearbyBadge(
                ScheduleChangeLabels.changed, kind: .mint,
                systemImage: "arrow.triangle.2.circlepath")
            } else if isMakeup {
              DearbyBadge(ScheduleChangeLabels.makeup, kind: .mint)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          if card.isLive {
            DearbyBadge("LIVE", systemImage: "dot.radiowaves.left.and.right")
          } else if card.state == "ENDED" {
            DearbyBadge("끝났어요", kind: .muted)
          }
          DearbyChevron()
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .navigationLinkIndicatorVisibility(.hidden)
      .accessibilityElement(children: .combine)
      if let current = card.current { line("지금", current) }
      if let next = card.next { line("다음", next) }
    }
    .padding(16)
    .dearbyCardSurface(cornerRadius: DearbyRadius.section)
  }

  @ViewBuilder
  private func line(_ label: String, _ entry: TimetableEntry) -> some View {
    let time = entry.start.flatMap { start in entry.end.map { TimetableLabels.timeRange(start, $0) }
    }
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(label)
        .dearbyText(.controlLabel)
        .foregroundStyle(Color(label == "지금" ? .mintForeground : .textSecondary))
        .frame(minWidth: 28, alignment: .leading)
      if entry.isChoice {
        NavigationLink(
          value: ActivityTimetableDestination(
            activityID: card.block.activityId, startsWithAll: true)
        ) {
          VStack(alignment: .leading, spacing: 2) {
            Text("\(TimetableLabels.choiceText(entry.count)) · 고르기")
              .dearbyText(.innerTitle)
              .foregroundStyle(Color.accentColor)
            if let time {
              Text("\(time) · 아직 고르지 않음").dearbyText(.caption).foregroundStyle(
                Color(.textSecondary))
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityHint("전체 시간표에서 골라요")
      } else if let item = entry.item {
        VStack(alignment: .leading, spacing: 2) {
          Text(item.isBreak ? "쉬는 시간 · \(item.title)" : item.title)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
          let meta = ActivityTimelineLabels.join([
            time, item.isBreak ? nil : TimetableLabels.meta(item, groups: []),
          ])
          if !meta.isEmpty {
            Text(meta).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
      }
    }
  }
}
