import SwiftUI

/// 홈의 오늘(계약 02 "홈의 오늘과 내 활동", 서버 timetable.md "오늘 카드", 시안 14): 빠른 단추 `오늘 시간표`(진행 중인 칸이 있으면 막대 셋)와
/// 구역 소제목 `오늘` + 날짜, 오늘 걸친 칸의 카드(둘까지). 카드는 `종류 · 주최`(서버 오늘 응답에 없어 내 활동에서 같은 활동을 찾아 쓰고 못 찾으면 뺀다) ·
/// 활동 이름 · 시각 · 장소, 진행 중이면 `LIVE`, `지금`(민트 칩) · `다음`(선 칩) 줄이다.
/// 고를 것이 남은 시간대는 제목 없이 `고를 항목 n개`와 오른쪽 `고르기 ›`이고 누르면 그 활동의 전체 시간표. 오늘 카드가 없으면 단추도 카드도 없다.
/// 오늘 칸을 "이 일정만" 고쳤으면 카드에 `바뀐 일정`, 보강이면 `보강`(칸에 실려 온다, 서버 timetable.md "회차 예외").
/// 취소된 회차는 오늘 응답에 오지 않는다(서버 기본값)
struct TodayTimetableSection: View {
  let cards: [TodayTimetableCard]
  /// 활동 id로 찾은 `종류 · 주최` 줄(내 활동에 없으면 nil)
  let kindLine: (String) -> String?
  /// 내 시간표를 연다(목록 줄 안의 `NavigationLink`는 단추 모양을 받지 않아 단추로 두고 홈이 push한다)
  let openMyTimetable: () -> Void

  var body: some View {
    let isLive = cards.contains(where: \.isLive)
    Section {
      Button(action: openMyTimetable) {
        HStack(spacing: 6) {
          Label("오늘 시간표", systemImage: "calendar.day.timeline.left")
          if isLive { DearbyLiveBars(color: Color(.tealFill)) }
        }
      }
      .buttonStyle(.dearby(.mint, size: .regular, fillsWidth: true))
      .accessibilityValue(isLive ? "진행 중" : "")
      .listRowInsets(.dearbyRow)
      .listRowSeparator(.hidden)
      HomeSectionHeader(
        title: "오늘", sub: CalendarDay.today().text(.full, today: .today()))
      ForEach(Array(cards.prefix(2).enumerated()), id: \.offset) { _, card in
        TodayTimetableCardView(card: card, kindLine: kindLine(card.block.activityId))
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
      }
      if cards.count > 2 {
        Button("오늘 일정 더 보기", action: openMyTimetable)
          .buttonStyle(.dearby(.mint, size: .small))
          .frame(maxWidth: .infinity)
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
      }
    }
  }
}

/// 오늘 카드의 `잠금 화면에 띄우기` · `그만 띄우기`(계약 02 "잠금 화면의 진행 중 표시"): 누르면 1시간 전 규칙과 상관없이 그 활동의 라이브 액티비티(다이나믹 아일랜드 포함)를
/// 바로 시작하고, 다시 누르면 끝낸다. 시스템 설정에서 라이브 액티비티가 꺼져 있으면 단추 대신 안내와 `설정 열기`다
private struct TodayLivePinRow: View {
  let activityID: String
  @Environment(\.openURL) private var openURL
  private let controller = TodayLiveActivityController.shared

  var body: some View {
    if controller.isEnabled {
      let isShown = controller.shownIDs.contains(activityID)
      Button {
        Task {
          if isShown {
            await controller.unpin(activityID)
          } else {
            await controller.pin(activityID)
          }
        }
      } label: {
        Label(
          isShown ? "그만 띄우기" : "잠금 화면에 띄우기",
          systemImage: isShown ? "iphone.slash" : "iphone.gen3.radiowaves.left.and.right")
      }
      .buttonStyle(.dearby(.mint, size: .small))
    } else {
      HStack(spacing: 10) {
        Text("설정에서 라이브 액티비티를 켜 주세요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .frame(maxWidth: .infinity, alignment: .leading)
        Button("설정 열기") {
          if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
        .buttonStyle(.dearby(.mint, size: .small))
      }
    }
  }
}

private struct TodayTimetableCardView: View {
  let card: TodayTimetableCard
  let kindLine: String?

  var body: some View {
    let block = card.block
    VStack(alignment: .leading, spacing: 12) {
      NavigationLink(value: ActivityTimetableDestination(activityID: block.activityId)) {
        // 바꾼 제목 · 시각 · 장소는 칸에 이미 들어 있다
        let meta = ActivityTimelineLabels.join([
          block.title, TimetableLabels.momentRange(block.from, block.to),
          ActivityLabels.placeLine(block.place),
        ])
        VStack(alignment: .leading, spacing: 4) {
          MyActivityCardHead(
            kindLine: kindLine, title: block.activityName, meta: meta.isEmpty ? nil : meta
          ) {
            if card.isLive {
              LiveBadge()
            } else if card.state == "ENDED" {
              DearbyBadge("끝났어요", kind: .muted)
            }
          }
          if block.changed || block.makeup {
            HStack(spacing: 6) { TimetableBlockBadges(block: block) }
          }
        }
        .contentShape(.rect)
      }
      .buttonStyle(.plain)
      .navigationLinkIndicatorVisibility(.hidden)
      .accessibilityElement(children: .combine)
      VStack(alignment: .leading, spacing: 10) {
        if let current = card.current { line("지금", current) }
        if let next = card.next { line("다음", next) }
      }
      if card.state != "ENDED" { TodayLivePinRow(activityID: block.activityId) }
    }
    .padding(16)
    .dearbyCardSurface(cornerRadius: DearbyRadius.section)
  }

  @ViewBuilder
  private func line(_ label: String, _ entry: TimetableEntry) -> some View {
    let time = entry.start.flatMap { start in entry.end.map { TimetableLabels.timeRange(start, $0) }
    }
    HStack(alignment: .top, spacing: 10) {
      Chip(label: label)
      if entry.isChoice {
        NavigationLink(
          value: ActivityTimetableDestination(
            activityID: card.block.activityId, startsWithAll: true)
        ) {
          HStack(alignment: .top, spacing: 4) {
            VStack(alignment: .leading, spacing: 1) {
              Text(TimetableLabels.choiceText(entry.count))
                .dearbyText(.innerTitle)
                .foregroundStyle(Color(.textPrimary))
              if let time {
                Text("\(time) · 아직 고르지 않음").dearbyText(.caption).monospacedDigit()
                  .foregroundStyle(Color(.textSecondary))
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 1) {
              Text("고르기").dearbyText(.controlLabel)
              Image(systemName: "chevron.right").font(.caption.weight(.bold)).accessibilityHidden(
                true)
            }
            .foregroundStyle(Color.accentColor)
            .padding(.top, 2)
          }
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityHint("전체 시간표에서 골라요")
      } else if let item = entry.item {
        VStack(alignment: .leading, spacing: 1) {
          Text(item.isBreak ? "쉬는 시간 · \(item.title)" : item.title)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
          let meta = ActivityTimelineLabels.join([
            time, item.isBreak ? nil : TimetableLabels.meta(item, groups: []),
          ])
          if !meta.isEmpty {
            Text(meta).dearbyText(.caption).monospacedDigit().foregroundStyle(
              Color(.textSecondary))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
      }
    }
  }
}

/// 진행 중 배지(시안 14): 청록 면 + 흰 막대 셋 + `LIVE` 12/700
private struct LiveBadge: View {
  var body: some View {
    HStack(spacing: 5) {
      DearbyLiveBars()
      Text("LIVE")
    }
    .font(.dearby(.badge))
    .foregroundStyle(.white)
    .padding(.horizontal, 10)
    .frame(minHeight: 24)
    .background(Color(.tealFill), in: .capsule)
    .fixedSize()
    .accessibilityLabel("LIVE")
  }
}

/// `지금`(민트 면) · `다음`(선) 칩: 너비 36, 12/700
private struct Chip: View {
  let label: String

  var body: some View {
    let isNow = label == "지금"
    Text(label)
      .dearbyText(.badge)
      .foregroundStyle(Color(isNow ? .mintForeground : .textSecondary))
      .frame(width: 40, height: 24)
      .background(isNow ? Color(.tealSoft) : .clear, in: .capsule)
      .overlay {
        if !isNow { Capsule().strokeBorder(Color(.divider), lineWidth: 1) }
      }
  }
}
