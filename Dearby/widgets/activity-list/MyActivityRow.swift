import SwiftUI

/// 내 활동 행 하나(시안 ① "행은 하나", 홈의 내 활동 묶음): 왼쪽 열 끝에 상태 글리프 줄, 글 열은 다음 일정 줄(굵은 라벨 + 청록 값)
/// (끝난 활동이면 회색 `활동 종료` · `탈락` 줄) → 장소 줄 → 아직 고르지 않은 구분 줄 → 진행 트랙(`MyActivityTrackBar`). 값은 고른 구분으로 해석한 것이다. 모집 줄은 없다(담은 활동은 모집이 끝났을 수 있다).
/// 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다
struct MyActivityRow: View {
  let item: MyActivity
  /// 오늘 진행 중인 활동이면 왼쪽 열 맨 아래에 `LIVE` 알약
  var isLive = false
  /// 참가 중인 활동의 과제 진행(홈): 있으면 다음 일정 줄 아래에 `과제` 줄
  var tasks: ActivityTasks?
  /// 오늘 일정이 있는 활동(홈, 계약 02 "앱의 Live 카드"): 다음 일정 줄 대신 `오늘` 시각 줄과 오늘의 장소를 보인다. 끝난 날이면 `끝났어요` 배지.
  /// 끝나지 않았으면 로고 아래 알약 자리(`liveSlot`)를 두고 부르는 쪽이 `LIVE` 토글을 얹는다
  var today: TodayTimetableCard?

  var body: some View {
    ActivityRowFrame(
      program: item.activity.program, name: item.activity.name,
      glyph: MyActivityLabels.glyph(item).map {
        DearbyStateGlyph(symbol: $0.kind.symbol, tint: $0.kind.tint, title: $0.title)
      },
      isLive: isLive, liveSlot: hasLiveSlot
    ) {
      if let today {
        todayLines(today)
      } else if let next = MyActivityLabels.nextLine(item) {
        DearbyMetaLine(systemImage: "calendar", label: next.label, value: "", lead: next.value)
      } else if let ended = MyActivityLabels.endedLine(item, today: .today()) {
        DearbyMetaLine(systemImage: "calendar", label: ended.label, value: ended.value)
      }
      if today == nil, let place = MyActivityLabels.placeLine(item) {
        DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
      }
      if let tasks {
        DearbyMetaLine(
          systemImage: "checkmark.square", label: "과제",
          value: MyActivityCardLabels.taskValue(tasks))
      }
      // 수료(서버 participation.md "수료"): 본인 기록이면 `본인이 기록함`
      if let completion = MyActivityLabels.completionValue(item) {
        DearbyMetaLine(systemImage: "checkmark.seal", label: "수료", value: completion)
      }
      // 지난 활동 추가의 "참여했어요"(본인 기록)
      if item.attendedAt != nil {
        DearbyMetaLine(systemImage: "person.fill.checkmark", label: "참여", value: "본인이 기록함")
      }
      // 호스트가 연 활동에 "참여했어요"로 낸 요청: 호스트가 확인할 때까지
      if item.isAwaitingConfirmation {
        DearbyMetaLine(systemImage: "hourglass", label: "참여 확인", value: "확인 기다리는 중")
      }
      ForEach(MyActivityLabels.trackLines(item)) { line in
        DearbyMetaLine(systemImage: line.symbol, label: line.name, value: line.values)
      }
      if let track = MyActivityTrack.track(item) {
        MyActivityTrackBar(track: track).padding(.top, 4)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(MyActivityLabels.spoken(item, tasks: tasks, today: today))
  }
}

extension MyActivityRow {
  /// 끝난 날에는 알약이 없다(`LIVE`로 띄울 것이 없다)
  var hasLiveSlot: Bool { today.map { $0.state != "ENDED" } ?? false }

  /// 오늘 시각 줄 · 장소 줄(오늘 칸의 장소를 먼저, 없으면 활동의 장소) · 바뀐 일정 · 보강 · 끝났어요
  @ViewBuilder
  fileprivate func todayLines(_ card: TodayTimetableCard) -> some View {
    let block = card.block
    if let time = TimetableLabels.momentRange(block.from, block.to) {
      DearbyMetaLine(systemImage: "clock", label: "오늘", value: time)
    }
    if let place = ActivityLabels.placeLine(block.place) ?? MyActivityLabels.placeLine(item) {
      DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
    }
    if block.changed || block.makeup {
      HStack(spacing: 6) { TimetableBlockBadges(block: block) }.padding(.top, 2)
    } else if card.state == "ENDED" {
      DearbyBadge("끝났어요", kind: .muted).padding(.top, 2)
    }
  }
}

extension MyActivityLabels.Glyph.Kind {
  /// 글리프 모양: 찜 빈 원 → 선발 중 반 찬 원 → 대기 중 고리 + 점 → 참여 중 · 끝남 꽉 찬 원
  var symbol: String {
    switch self {
    case .bookmarked: "circle"
    case .selecting, .awaitingConfirmation: "circle.lefthalf.filled"
    case .waiting: "circle.inset.filled"
    case .participating, .ended: "circle.fill"
    }
  }

  /// 찜 · 끝남은 회색, 선발 중은 호박색(결과를 기다리는 상태), 대기 중 · 참여 중은 청록(확정된 상태).
  /// 청록 글자는 채움색(`TealFill`)이 아니라 다크에서 밝아지는 `accentColor`다
  var tint: Color {
    switch self {
    case .bookmarked, .ended: Color(.textSecondary)
    case .selecting, .awaitingConfirmation: Color(.amber)
    case .waiting, .participating: Color.accentColor
    }
  }
}
