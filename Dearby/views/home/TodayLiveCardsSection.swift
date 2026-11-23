import SwiftUI

/// 홈 맨 위의 Live 카드(계약 02 "앱의 Live 카드", 2026-11-23): 지금 잠금 화면에 라이브 액티비티가 떠 있는 활동(30분 전 규칙으로 저절로 뜬 것과
/// `LIVE` 알약으로 띄운 것 모두, `TodayLiveActivityController.shownIDs`)만 잠금 화면 모양 그대로 카드로 보인다(`TodayLockScreenView`를 위젯 확장과 함께 쓴다).
/// 활동 이름, 지금 항목과 장소(시작 전에는 첫 항목과 시작 시각), 다음 항목과 시작 시각, 다음까지 남은 시간이고 고를 항목이 남은 시간대는 `고를 항목 n개`다.
/// 카드의 머리 줄 `LIVE`가 켜진 알약 토글이라 누르면 끄고(카드가 사라지고 내 활동 줄로 돌아간다), 카드를 누르면 그 활동의 오늘 "내 일정"으로 간다.
/// 진행 중인 것, 곧 시작하는 것 순으로 쌓고 둘까지 보인다. 나머지는 `오늘 일정 더 보기`로 내 시간표에 보낸다. 켜진 것이 없으면 이 자리는 비운다
struct TodayLiveCardsSection: View {
  let cards: [TodayLiveCards.Card]
  /// 보이지 못한 카드가 더 있는지
  let hasMore: Bool
  /// 내 시간표를 연다(목록 줄 안의 `NavigationLink`는 단추 모양을 받지 않아 단추로 두고 홈이 push한다)
  let openMyTimetable: () -> Void

  var body: some View {
    Section {
      ForEach(cards) { card in
        TodayLiveCard(card: card)
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
      }
      if hasMore {
        Button("오늘 일정 더 보기", action: openMyTimetable)
          .buttonStyle(.dearby(.mint, size: .small))
          .frame(maxWidth: .infinity)
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
      }
    }
  }
}

/// 빠른 단추 `오늘 시간표`(진행 중인 칸이 있으면 막대 셋): 오늘 일정이 있는 날에만
struct TodayQuickButton: View {
  let isLive: Bool
  let openMyTimetable: () -> Void

  var body: some View {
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
    }
  }
}

/// Live 카드 하나: 잠금 화면 카드(어두운 면 · 흰 글자 고정이라 라이트에서도 같다)를 큰 모서리(20) 카드 면에 얹는다.
/// 머리 줄 `LIVE` 자리에 알약 자리(`RowLiveSlotKey`)를 두고 토글은 링크 밖에서 얹어 따로 눌린다(화면 읽기에서도 따로)
private struct TodayLiveCard: View {
  let card: TodayLiveCards.Card

  var body: some View {
    NavigationLink(value: ActivityTimetableDestination(activityID: card.plan.attributes.activityID))
    {
      // 시점이 바뀌는 시각(지금 항목의 끝 · 다음 시작)마다 다시 그린다. 남은 시간 · 진행 막대는 스스로 흐른다
      TimelineView(.explicit(card.redrawDates())) { context in
        TodayLockScreenView(
          attributes: card.plan.attributes, state: card.plan.state, now: context.date,
          liveToggle: AnyView(
            DearbyLivePill()
              .hidden()
              .anchorPreference(key: RowLiveSlotKey.self, value: .bounds) { $0 }
          )
        )
      }
      .clipShape(shape)
      .dearbyCardSurface(
        cornerRadius: DearbyRadius.card, fill: TodayActivityAttributes.lockScreenSurface
      )
      .accessibilityElement(children: .combine)
    }
    .buttonStyle(.dearbyPress(cornerRadius: DearbyRadius.card))
    .navigationLinkIndicatorVisibility(.hidden)
    .todayLiveToggleOverlay(activityID: card.plan.attributes.activityID)
  }

  private var shape: RoundedRectangle {
    RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
  }
}

/// 홈 맨 위 Live 카드의 대상을 고른다: `shownIDs`(지금 잠금 화면에 떠 있는 활동)와 오늘 카드의 시간표(`TodayLiveActivityController.plans`)를 맞춘다
enum TodayLiveCards {
  struct Card: Identifiable {
    let plan: TodayLiveActivityController.Plan
    var id: String { plan.attributes.activityID }

    /// 카드를 다시 그릴 시각: 지금과, 앞으로 올 항목의 시작 · 끝(지금 · 다음이 바뀐다)
    func redrawDates(now: Date = .now) -> [Date] {
      let changes = plan.state.items.flatMap { [$0.start, $0.end] }.filter { $0 > now }
      return ([now] + changes).sorted()
    }
  }

  /// 카드로 보일 활동(진행 중인 것, 곧 시작하는 것 순). 끝난 것은 뺀다(라이브 액티비티가 "끝났어요"로 남아도 내 활동 줄에 있다)
  static func cards(
    todayCards: [TodayTimetableCard], shownIDs: Set<String>, now: Date = .now
  ) -> [Card] {
    guard !shownIDs.isEmpty else { return [] }
    var seen = Set<String>()
    return TodayLiveActivityController.plans(from: todayCards)
      .filter {
        shownIDs.contains($0.attributes.activityID) && $0.state.snapshot(at: now).phase != .ended
      }
      .filter { seen.insert($0.attributes.activityID).inserted }
      .sorted { lhs, rhs in
        let lhsLive = lhs.state.snapshot(at: now).phase == .live
        let rhsLive = rhs.state.snapshot(at: now).phase == .live
        if lhsLive != rhsLive { return lhsLive }
        return (lhs.state.start ?? .distantFuture) < (rhs.state.start ?? .distantFuture)
      }
      .map(Card.init)
  }
}
