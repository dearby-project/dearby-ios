import ActivityKit
import SwiftUI
import WidgetKit

/// 잠금 화면 · 다이나믹 아일랜드의 진행 중 표시(계약 02 "잠금 화면의 진행 중 표시"). 내용은 홈의 오늘 카드와 같다.
///
/// * 시점은 그릴 때의 시각과 상태에 실린 항목 시각으로 정한다(`ContentState.snapshot(at:)`). 남은 시간은 `Text(timerInterval:)`이라
///   다시 그리지 않아도 흐르고, 앱이 넣은 `staleDate`(다음 시점)가 지나면 시스템이 다시 그려 지금 · 다음이 바뀐다
/// * 잠금 화면: 활동 이름, 지금 항목과 장소(시작 전에는 첫 항목과 시작 시각), 다음 항목과 시작 시각, 다음까지 남은 시간
/// * 다이나믹 아일랜드: 좁게는 활동 이름 첫 글자와 남은 시간, 넓게는 잠금 화면과 같은 내용
/// * 고를 것이 남은 시간대는 제목 대신 `고를 항목 n개`
/// * 누르면 그 활동의 오늘 "내 일정"(`dearby://activities/{id}/timetable`)
struct TodayLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: TodayActivityAttributes.self) { context in
      TodayLockScreenView(attributes: context.attributes, state: context.state, now: .now)
        // 시스템이 잠금 화면의 라이브 액티비티를 어둡게 그리니 면도 어둡게 둔다(시안 ㉕)
        .activityBackgroundTint(Color(red: 0x16 / 255, green: 0x1A / 255, blue: 0x24 / 255))
        .activitySystemActionForegroundColor(.white)
        .widgetURL(context.attributes.url)
    } dynamicIsland: { context in
      let now = Date.now
      let snapshot = context.state.snapshot(at: now)
      return DynamicIsland {
        // 넓게: 위 줄은 첫 글자 · 활동 이름과 시점 배지, 아래는 잠금 화면과 같은 지금 · 다음과 남은 시간
        DynamicIslandExpandedRegion(.leading, priority: 1) {
          HStack(spacing: 8) {
            ActivityInitialMark(initial: context.attributes.initial, size: 28)
            Text(context.attributes.activityName)
              .widgetText(.headline)
              .foregroundStyle(Color(.textPrimary))
              .lineLimit(1)
          }
          .padding(.leading, 4)
          // 긴 이름은 카메라 옆이 좁아 잘리니 카메라 아래 줄로 내린다
          .dynamicIsland(verticalPlacement: .belowIfTooWide)
        }
        DynamicIslandExpandedRegion(.trailing) {
          PhaseBadge(phase: snapshot.phase)
            .padding(.trailing, 4)
            .frame(maxHeight: .infinity)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack(alignment: .bottom, spacing: 12) {
            TodayLines(snapshot: snapshot, dense: true)
              .frame(maxWidth: .infinity, alignment: .leading)
            CountdownColumn(snapshot: snapshot, now: now, alignment: .trailing)
          }
          .padding(.horizontal, 4)
          .padding(.top, 4)
        }
      } compactLeading: {
        ActivityInitialMark(initial: context.attributes.initial, size: 22)
      } compactTrailing: {
        CompactCountdown(snapshot: snapshot, now: now)
      } minimal: {
        ActivityInitialMark(initial: context.attributes.initial, size: 22)
      }
      .widgetURL(context.attributes.url)
      .keylineTint(Color(.tealFill))
    }
  }
}

// MARK: 잠금 화면

/// 잠금 화면 카드(시안 ㉕-a · ㉕-b): 어두운 면에 `LIVE`(초록 점) · 남은 시간 → 지금 항목 제목(17/700) → 활동 이름 → 다음 항목 → 진행 막대.
/// 항목 사이 빈 시간이면 이동 모드(청록 `○○로 이동` → 다음 항목 → 빈 시간이 얼마나 지났는지 막대), 시작 전은 첫 항목과 시작까지 남은 시간,
/// 끝났으면 `오늘 일정이 모두 끝났어요`다. 시스템이 잠금 화면의 라이브 액티비티를 라이트 모드에서도 어둡게 그려 글자는 흰색으로 고정한다.
/// 안내를 끄는 단추는 두지 않는다(계약 02: 끄는 곳은 iOS 시스템 설정)
struct TodayLockScreenView: View {
  let attributes: TodayActivityAttributes
  let state: TodayActivityAttributes.ContentState
  let now: Date

  private static let live = Color(red: 0x30 / 255, green: 0xD1 / 255, blue: 0x58 / 255)
  private static let teal = Color(red: 0x5F / 255, green: 0xD4 / 255, blue: 0xD2 / 255)

  var body: some View {
    let snapshot = state.snapshot(at: now)
    VStack(alignment: .leading, spacing: 6) {
      switch snapshot.phase {
      case .live:
        if let current = snapshot.current {
          session(current, next: snapshot.next)
        } else if let next = snapshot.next {
          moving(to: next)
        }
      case .before:
        if let first = snapshot.next { beforeStart(first) }
      case .ended:
        ended
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// 위 줄: 시점 표시(왼쪽)와 남은 시간(오른쪽)
  private func header(
    _ label: String, dot: Color, trailing: some View
  ) -> some View {
    HStack(spacing: 6) {
      Circle().fill(dot).frame(width: 8, height: 8)
      Text(label)
        .font(.custom("Pretendard-Bold", size: 12, relativeTo: .caption))
        .foregroundStyle(dot)
      Spacer(minLength: 8)
      trailing
    }
  }

  private func remaining(until target: Date, suffix: String, color: Color = .white) -> some View {
    HStack(spacing: 4) {
      Text(timerInterval: now...max(target, now.addingTimeInterval(1)), countsDown: true)
        .monospacedDigit()
        .multilineTextAlignment(.trailing)
      Text(suffix)
    }
    .font(.custom("Pretendard-SemiBold", size: 13, relativeTo: .footnote))
    .foregroundStyle(color)
  }

  private func activityName(_ opacity: Double = 0.7) -> some View {
    Text(attributes.activityName)
      .widgetText(.caption)
      .foregroundStyle(.white.opacity(opacity))
      .lineLimit(1)
  }

  private func nextLine(_ next: TodayActivityItem?) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      if let next {
        Text(next.displayTitle)
          .widgetText(.controlLabel)
          .foregroundStyle(.white)
          .lineLimit(1)
        Text(
          "→ "
            + ([
              "\(TodayLines.clock(next.start)) 시작", next.placeText,
            ].compactMap { $0 }.joined(separator: " · "))
        )
        .font(.custom("Pretendard-Regular", size: 12, relativeTo: .caption))
        .foregroundStyle(.white.opacity(0.65))
        .lineLimit(1)
      }
    }
    .padding(.top, 6)
  }

  private func bar(_ range: ClosedRange<Date>) -> some View {
    ProgressView(timerInterval: range, countsDown: false) {
      EmptyView()
    } currentValueLabel: {
      EmptyView()
    }
    .progressViewStyle(.linear)
    .tint(Self.teal)
    .padding(.top, 8)
  }

  private func session(_ current: TodayActivityItem, next: TodayActivityItem?) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      header("LIVE", dot: Self.live, trailing: remaining(until: current.end, suffix: "남음"))
      Text(current.displayTitle)
        .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
        .foregroundStyle(.white)
        .lineLimit(2)
      activityName()
      nextLine(next)
      bar(current.start...max(current.end, current.start.addingTimeInterval(1)))
    }
  }

  /// 이동 모드: 지난 항목의 끝부터 다음 항목의 시작까지를 막대로 보인다
  private func moving(to next: TodayActivityItem) -> some View {
    let previousEnd =
      state.items.filter { $0.end <= now }.map(\.end).max() ?? now.addingTimeInterval(-60)
    return VStack(alignment: .leading, spacing: 6) {
      header(
        "LIVE", dot: Self.live,
        trailing: remaining(until: next.start, suffix: "후 시작", color: Self.teal))
      HStack(spacing: 8) {
        Image(systemName: "figure.walk")
          .font(.system(size: 20, weight: .semibold))
        Text(next.placeText.map { "\($0)(으)로 이동" } ?? "다음 항목으로 이동")
          .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
          .lineLimit(1)
      }
      .foregroundStyle(Self.teal)
      Text(next.displayTitle)
        .widgetText(.controlLabel)
        .foregroundStyle(.white)
        .lineLimit(1)
      activityName()
      bar(previousEnd...max(next.start, previousEnd.addingTimeInterval(1)))
    }
  }

  private func beforeStart(_ first: TodayActivityItem) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      header(
        "시작 전", dot: .white.opacity(0.6),
        trailing: remaining(until: first.start, suffix: "후 시작"))
      Text(first.displayTitle)
        .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
        .foregroundStyle(.white)
        .lineLimit(2)
      activityName()
      Text(
        ["\(TodayLines.clock(first.start)) 시작", first.placeText].compactMap { $0 }.joined(
          separator: " · ")
      )
      .font(.custom("Pretendard-Regular", size: 12, relativeTo: .caption))
      .foregroundStyle(.white.opacity(0.65))
    }
  }

  private var ended: some View {
    VStack(alignment: .leading, spacing: 6) {
      Label("오늘 일정이 모두 끝났어요", systemImage: "checkmark.circle")
        .font(.custom("Pretendard-Bold", size: 17, relativeTo: .headline))
        .foregroundStyle(.white)
      activityName()
    }
  }
}

// MARK: 지금 · 다음

/// 시점에 따른 줄: 시작 전은 첫 항목, 진행 중은 지금 · 다음, 끝나면 `오늘 일정이 모두 끝났어요`
struct TodayLines: View {
  let snapshot: TodayActivitySnapshot
  /// 한 항목을 한 줄로(제목 · 장소 · 시각). 높이가 낮은 넓은 다이나믹 아일랜드에서 쓴다
  var dense = false

  var body: some View {
    VStack(alignment: .leading, spacing: dense ? 4 : 8) {
      switch snapshot.phase {
      case .before:
        if let first = snapshot.next {
          line(
            "첫 항목", first,
            detail: join(["\(Self.clock(first.start)) 시작", first.placeText]))
        }
      case .live:
        if let current = snapshot.current {
          line("지금", current, detail: current.placeText ?? "~ \(Self.clock(current.end))")
        }
        if let next = snapshot.next {
          line("다음", next, detail: join(["\(Self.clock(next.start)) 시작", next.placeText]))
        }
      case .ended:
        Label("오늘 일정이 모두 끝났어요", systemImage: "checkmark.circle")
          .widgetText(.innerTitle)
          .foregroundStyle(Color(.textSecondary))
      }
    }
  }

  private func line(_ label: String, _ item: TodayActivityItem, detail: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(label)
        .widgetText(.controlLabel)
        .foregroundStyle(label == "지금" ? Color(.accent) : Color(.textSecondary))
        .frame(minWidth: 28, alignment: .leading)
      let title = Text(item.displayTitle)
        .widgetText(.innerTitle)
        .foregroundStyle(item.isChoice ? Color(.accent) : Color(.textPrimary))
        .lineLimit(1)
      let detail = Text(detail)
        .widgetText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .lineLimit(1)
      if dense {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
          title.layoutPriority(1)
          detail
        }
      } else {
        VStack(alignment: .leading, spacing: 2) {
          title
          detail
        }
      }
    }
    .accessibilityElement(children: .combine)
  }

  private func join(_ parts: [String?]) -> String {
    parts.compactMap { $0 }.joined(separator: " · ")
  }

  /// `10:50`. 항목 시각은 서울 시각이다(앱의 시간표 · 오늘 카드와 같게)
  static func clock(_ date: Date) -> String {
    var style = Date.FormatStyle(date: .omitted, time: .shortened)
    style.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
    style.locale = Locale(identifier: "en_GB")
    return date.formatted(style)
  }
}

// MARK: 남은 시간

/// 다음까지 남은 시간(시작 전은 시작까지, 다음 항목이 없으면 지금 항목의 끝까지). 끝났으면 그리지 않는다
struct CountdownColumn: View {
  let snapshot: TodayActivitySnapshot
  let now: Date
  var alignment: HorizontalAlignment = .trailing

  var body: some View {
    if let target = snapshot.countdownTarget, target > now {
      VStack(alignment: alignment, spacing: 2) {
        Text(caption)
          .widgetText(.caption)
          .foregroundStyle(Color(.textSecondary))
        Text(timerInterval: now...target, countsDown: true)
          .widgetText(.countdown)
          .monospacedDigit()
          .foregroundStyle(Color(.accent))
          .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
          .frame(maxWidth: target.timeIntervalSince(now) >= 3600 ? 104 : 72, alignment: .trailing)
      }
      .accessibilityElement(children: .combine)
    }
  }

  private var caption: String {
    switch snapshot.phase {
    case .before: "시작까지"
    case .live: snapshot.next == nil ? "끝까지" : "다음까지"
    case .ended: ""
    }
  }
}

/// 좁은 다이나믹 아일랜드의 남은 시간. 끝났으면 확인 표시
struct CompactCountdown: View {
  let snapshot: TodayActivitySnapshot
  let now: Date

  var body: some View {
    if let target = snapshot.countdownTarget, target > now {
      Text(timerInterval: now...target, countsDown: true)
        .widgetText(.controlLabel)
        .monospacedDigit()
        .foregroundStyle(Color(.accent))
        .multilineTextAlignment(.trailing)
        .frame(maxWidth: target.timeIntervalSince(now) >= 3600 ? 56 : 40)
    } else {
      Image(systemName: "checkmark")
        .font(.caption.weight(.bold))
        .foregroundStyle(Color(.accent))
        .accessibilityLabel("끝났어요")
    }
  }
}

// MARK: 미리보기

extension TodayActivityAttributes {
  fileprivate static let preview = TodayActivityAttributes(
    activityID: "ac000000-0000-4000-8000-000000000005", activityName: "테크 컨퍼런스 2026 겨울")
}

extension TodayActivityAttributes.ContentState {
  /// 지금이 키노트 20분째인 오늘
  fileprivate static var preview: Self {
    let base = Date.now.addingTimeInterval(-20 * 60)
    func at(_ minutes: Double) -> Date { base.addingTimeInterval(minutes * 60) }
    return Self(items: [
      TodayActivityItem(
        title: "오프닝 키노트", isBreak: false, start: at(0), end: at(40), place: "1홀", online: false),
      TodayActivityItem(
        title: nil, choiceCount: 3, isBreak: false, start: at(50), end: at(90), place: nil,
        online: false),
      TodayActivityItem(
        title: "점심", isBreak: true, start: at(90), end: at(150), place: nil, online: false),
    ])
  }
}

#Preview("잠금 화면", as: .content, using: TodayActivityAttributes.preview) {
  TodayLiveActivityWidget()
} contentStates: {
  TodayActivityAttributes.ContentState.preview
}

#Preview("넓은 아일랜드", as: .dynamicIsland(.expanded), using: TodayActivityAttributes.preview) {
  TodayLiveActivityWidget()
} contentStates: {
  TodayActivityAttributes.ContentState.preview
}
