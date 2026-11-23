import SwiftUI

/// 홈의 오늘(계약 02 "홈의 오늘과 내 활동", 서버 timetable.md "오늘 카드", 시안 14): 빠른 단추 `오늘 시간표`(진행 중인 칸이 있으면 막대 셋)와
/// 구역 소제목 `오늘` + 날짜, 오늘 걸친 칸의 카드(둘까지). 카드는 `종류 · 주최`(서버 오늘 응답에 없어 내 활동에서 같은 활동을 찾아 쓰고 못 찾으면 뺀다) ·
/// 활동 이름 · 시각 · 장소, 진행 중이면 `LIVE`, `지금`(민트 칩) · `다음`(선 칩) 줄이다.
/// 고를 것이 남은 시간대는 제목 없이 `고를 항목 n개`와 오른쪽 `고르기 ›`이고 누르면 그 활동의 전체 시간표. 오늘 카드가 없으면 단추도 카드도 없다.
/// 오늘 칸을 "이 일정만" 고쳤으면 카드에 `바뀐 일정`, 보강이면 `보강`(칸에 실려 온다, 서버 timetable.md "회차 예외").
/// 취소된 회차는 오늘 응답에 오지 않는다(서버 기본값)
struct TodayTimetableSection: View {
  let cards: [TodayTimetableCard]
  /// 활동 id로 찾은 내 활동(종류 · 썸네일 · 조직은 서버 오늘 응답에 없어 여기서 가져온다. 없으면 nil)
  let activity: (String) -> MyActivity?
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
        TodayTimetableCardView(card: card, mine: activity(card.block.activityId))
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

/// 오늘 카드의 Live 아이콘 단추(계약 02 "잠금 화면의 진행 중 표시", 2026-11-23 사용자 결정 "프로그램 로고 아래에 Live 로띠 아이콘 버튼"):
/// 썸네일 바로 아래 빈자리에 얹고 그 자리(썸네일 폭 64 × 44) 전체가 눌린다. 그림은 24pt `DearbyLiveIcon`(직접 만든 Lottie)이다.
///
/// * 꺼짐: 멈춘 아이콘(보조 글자색). 누르면 30분 전 규칙과 상관없이 그 활동의 라이브 액티비티(다이나믹 아일랜드 포함)를 바로 띄우고(`pin`)
///   아이콘이 강조색으로 움직인다(전파가 퍼지는 1.4초 고리, 동작 줄이기면 정지). 다시 누르면 내린다(`unpin`)
/// * 시스템 설정에서 라이브 액티비티가 꺼져 있으면 아이콘을 흐리게 두고, 누르면 켜는 방법과 `설정 열기`를 알림창으로 알린다
/// * 화면 읽기: 이름 `잠금 화면에 띄우기` · `그만 띄우기`, 켜짐은 `isSelected`
private struct TodayLiveButton: View {
  let activityID: String
  @Environment(\.openURL) private var openURL
  @State private var isExplainingOff = false
  private let controller = TodayLiveActivityController.shared

  var body: some View {
    let isEnabled = controller.isEnabled
    let isShown = isEnabled && controller.shownIDs.contains(activityID)
    Button {
      guard isEnabled else {
        isExplainingOff = true
        return
      }
      Task {
        if isShown {
          await controller.unpin(activityID)
        } else {
          await controller.pin(activityID)
        }
      }
    } label: {
      DearbyLiveIcon(isOn: isShown)
        .opacity(isEnabled ? 1 : 0.4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
    }
    .buttonStyle(.dearbyPress(cornerRadius: DearbyRadius.control))
    .accessibilityLabel(isShown ? "그만 띄우기" : "잠금 화면에 띄우기")
    .accessibilityAddTraits(isShown ? .isSelected : [])
    .accessibilityHint(isEnabled ? "" : "라이브 액티비티가 꺼져 있어요. 누르면 켜는 방법을 알려 줘요")
    .alert("라이브 액티비티가 꺼져 있어요", isPresented: $isExplainingOff) {
      Button("설정 열기") {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
      }
      Button("닫기", role: .cancel) {}
    } message: {
      Text("설정의 Dearby에서 라이브 액티비티를 켜면 오늘 일정을 잠금 화면과 다이나믹 아일랜드에 띄울 수 있어요.")
    }
  }
}

private struct TodayTimetableCardView: View {
  let card: TodayTimetableCard
  /// 같은 활동의 내 활동(없으면 종류 · 조직 줄 없이 이름 첫 글자 타일)
  let mine: MyActivity?
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let block = card.block
    VStack(alignment: .leading, spacing: 10) {
      // Live 아이콘 단추는 썸네일 바로 아래 빈자리에 링크 밖에서 얹는다(링크와 겹치지 않고 따로 눌리며, 화면 읽기에서도 따로 읽힌다)
      HStack(alignment: .top, spacing: 4) {
        link
        // 썸네일이 없는 카드(내 활동에서 같은 활동을 못 찾음)는 단추를 오른쪽 위에 둔다
        if hasLiveButton, mine?.activity.program == nil {
          TodayLiveButton(activityID: block.activityId).frame(width: 44, height: 44)
        }
      }
      .overlayPreferenceValue(RowThumbnailSlotKey.self) { anchor in
        if hasLiveButton, let anchor {
          GeometryReader { proxy in
            let slot = proxy[anchor]
            TodayLiveButton(activityID: block.activityId)
              .frame(width: slot.width, height: slot.height)
              .position(x: slot.midX, y: slot.midY)
          }
        }
      }
      // 지금 · 다음 줄은 글 열(왼쪽 76)에 맞춘다
      if card.current != nil || card.next != nil {
        VStack(alignment: .leading, spacing: 10) {
          if let current = card.current { line("지금", current) }
          if let next = card.next { line("다음", next) }
        }
        .padding(.leading, 76)
      }
    }
  }

  /// 끝난 카드에는 Live 단추가 없다
  private var hasLiveButton: Bool { card.state != "ENDED" }

  /// 카드 윗부분(종류 · 썸네일 · 이름 · 시각 · 장소): 그 활동의 내 일정으로 가는 링크
  private var link: some View {
    let block = card.block
    return NavigationLink(value: ActivityTimetableDestination(activityID: block.activityId)) {
      // 간결 행(시안 `row.cz`): 종류 → 썸네일 → (Live 단추 자리) → 상태 → LIVE, 글 열은 조직 줄 → 활동 이름 → 오늘 시각 · 장소
      if let program = mine?.activity.program {
        ActivityRowFrame(
          program: program, name: block.activityName,
          glyph: mine.flatMap(MyActivityLabels.glyph).map {
            DearbyStateGlyph(symbol: $0.kind.symbol, tint: $0.kind.tint, title: $0.title)
          },
          isLive: card.isLive,
          thumbnailSlot: hasLiveButton ? 44 : nil
        ) { info }
      } else {
        VStack(alignment: .leading, spacing: 3) {
          // 큰 글씨에서 알약이 이름 옆에 못 앉으면 이름 아래로 내린다
          ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
              title
              if card.isLive { DearbyLivePill() }
            }
            VStack(alignment: .leading, spacing: 6) {
              title
              if card.isLive { DearbyLivePill() }
            }
          }
          info
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .navigationLinkIndicatorVisibility(.hidden)
    .accessibilityElement(children: .combine)
  }

  private var title: some View {
    Text(card.block.activityName)
      .dearbyText(.headline)
      .foregroundStyle(Color(.textPrimary))
  }

  @ViewBuilder
  private var info: some View {
    let block = card.block
    if let time = TimetableLabels.momentRange(block.from, block.to) {
      DearbyMetaLine(systemImage: "clock", label: "오늘", value: time)
    }
    if let place = ActivityLabels.placeLine(block.place) {
      DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
    }
    if block.changed || block.makeup {
      HStack(spacing: 6) { TimetableBlockBadges(block: block) }.padding(.top, 2)
    } else if card.state == "ENDED" {
      DearbyBadge("끝났어요", kind: .muted).padding(.top, 2)
    }
  }

  private func choiceText(_ entry: TimetableEntry, time: String?) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(TimetableLabels.choiceText(entry.count))
        .dearbyText(.innerTitle)
        .foregroundStyle(Color(.textPrimary))
      if let time {
        Text("\(time) · 아직 고르지 않음").dearbyText(.caption).monospacedDigit()
          .foregroundStyle(Color(.textSecondary))
      }
    }
  }

  /// 카드 전체가 시간표로 가는 링크라 `고르기`는 따로 눌리는 44pt 단추다(전체 시간표에서 고른다)
  private var chooseLink: some View {
    NavigationLink(
      value: ActivityTimetableDestination(activityID: card.block.activityId, startsWithAll: true)
    ) {
      HStack(spacing: 1) {
        Text("고르기").dearbyText(.controlLabel).lineLimit(1)
        Image(systemName: "chevron.right").font(.caption.weight(.bold)).accessibilityHidden(true)
      }
      .fixedSize()
      .foregroundStyle(Color.accentColor)
      .padding(.horizontal, 8)
      .frame(minWidth: 44, minHeight: 44)
      .contentShape(.rect)
    }
    .buttonStyle(.dearbyPress(cornerRadius: 12))
    .navigationLinkIndicatorVisibility(.hidden)
    .accessibilityLabel("고르기")
    .accessibilityHint("전체 시간표에서 골라요")
  }

  @ViewBuilder
  private func line(_ label: String, _ entry: TimetableEntry) -> some View {
    let time = entry.start.flatMap { start in entry.end.map { TimetableLabels.timeRange(start, $0) }
    }
    // 접근성 글자 크기에서는 칩을 글 위에 쌓는다(옆에 두면 글 열이 70pt 남짓으로 좁아진다)
    let layout =
      typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
      : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
    layout {
      Chip(label: label)
      if entry.isChoice {
        // `고르기 ›`는 글 옆에 두고, 접근성 글자 크기에서는 글 아래로 내린다
        let choiceLayout =
          typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
          : AnyLayout(HStackLayout(alignment: .center, spacing: 4))
        choiceLayout {
          choiceText(entry, time: time).frame(maxWidth: .infinity, alignment: .leading)
          chooseLink
        }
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

/// `지금`(민트 면) · `다음`(선) 칩: 최소 36×24, 12/700. 큰 글씨에서는 글자와 함께 커지고 잘리지 않는다(`fixedSize`)
private struct Chip: View {
  let label: String

  var body: some View {
    let isNow = label == "지금"
    Text(label)
      .dearbyText(.badge)
      .lineLimit(1)
      .foregroundStyle(Color(isNow ? .mintForeground : .textSecondary))
      .padding(.horizontal, 6)
      .frame(minWidth: 36, minHeight: 24)
      .fixedSize()
      .background(isNow ? Color(.tealSoft) : .clear, in: .capsule)
      .overlay {
        if !isNow { Capsule().strokeBorder(Color(.divider), lineWidth: 1) }
      }
  }
}
