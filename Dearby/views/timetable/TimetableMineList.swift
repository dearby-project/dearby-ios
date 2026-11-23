import SwiftUI

/// 내 일정(서버 "내 일정"의 `blocks`)의 타임라인(시안 NT7 ⑫ + 보드 11): 전체 시간마다 한 줄기로 위에서 아래로 시간순이다.
/// 왼쪽 시간 열(시작 굵게 · 끝 보조색)과 오른쪽 카드:
/// 모양은 1세대 "행사 일정"처럼 점을 잇는 선(카드 면 · 줄 구분선 없음): 왼쪽 시간, 가운데 점, 오른쪽 제목과 트랙 알약 · 발표자.
/// * 내가 담은 세션과 내 트랙의 세션: 청록 점(담은 항목은 체크 든 점). 누르면 항목 시트
/// * 공통 세션(대상 트랙이 없는 항목): 표시 이름 알약(`KEYNOTE`). 쉬는 시간: 옅은 제목 + 속 빈 점(누를 수 없음)
/// * 고를 것이 남은 시간대(`CHOICE`): 속 빈 점 + `아직 고르지 않았어요 · 고르기 ›`(제목 없이 개수만). 누르면 전체의 그 시간으로
/// * 담은 항목끼리 겹치면 한 행에 쌓고 위에 `같은 시간대에 세션이 겹쳐요`
/// * 줄 사이에 5분 넘게 비면 얇은 간격 행(`10분`)
/// * 지금(오늘이고 시각이 행 안)인 행은 민트 띠 + 제목 위 `진행 중`이고 처음에 그 행으로 스크롤한다
struct TimetableMineList: View {
  let blocks: [TimetableBlock]
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  let open: (TimetableItem) -> Void
  let choose: (TimetableBlock, TimetableEntry) -> Void
  @State private var didScrollToNow = false
  @State private var position = ScrollPosition()

  /// 지금 행을 화면 위쪽에 걸치게(맨 위에 붙이면 앞뒤가 안 보인다)
  private static let nowAnchor = UnitPoint(x: 0.5, y: 0.2)

  var body: some View {
    if blocks.allSatisfy({ $0.entries.isEmpty }) {
      ContentUnavailableView("아직 내 일정이 없어요", systemImage: "calendar")
    } else {
      TimelineView(.everyMinute) { context in
        timeline(now: TimetableClock.now(context.date))
      }
    }
  }

  private struct TimelineSection {
    let index: Int
    let block: TimetableBlock
    let rows: [TimetableMineRow]
  }

  private func timeline(now: Date) -> some View {
    let sections = blocks.enumerated().map {
      TimelineSection(
        index: $0.offset, block: $0.element,
        rows: TimetableMineRows.rows($0.element.entries, idPrefix: "\($0.offset)"))
    }
    let nowID = sections.lazy.flatMap { section in
      section.rows.lazy.filter { $0.contains(now) }.map(\.id)
    }.first
    return ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(sections, id: \.index) { section in
          if blocks.count > 1 { header(section.block) }
          ForEach(section.rows) { row in
            TimetableMineRowView(
              row: row, isNow: row.contains(now), groups: groups,
              isFirstRow: row.id == section.rows.first?.id,
              isLastRow: row.id == section.rows.last?.id, open: open
            ) { entry in choose(section.block, entry) }
          }
        }
      }
      .scrollTargetLayout()
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 16)
    }
    .scrollPosition($position)
    .task {
      guard !didScrollToNow else { return }
      didScrollToNow = true
      guard let nowID else { return }
      // 첫 배치가 끝난 뒤에야 행의 자리를 안다
      try? await Task.sleep(for: .milliseconds(150))
      position.scrollTo(id: nowID, anchor: Self.nowAnchor)
    }
    .safeAreaInset(edge: .bottom) { remainingButton(sections, now: now) }
  }

  private func header(_ block: TimetableBlock) -> some View {
    Text(
      ActivityTimelineLabels.join([
        block.title, block.from.map { $0.day.text(.parenthesized, today: .today()) },
        SchedulePlaces.name(block.place),
      ])
    )
    .dearbyText(.headline)
    .foregroundStyle(Color(.textPrimary))
    .padding(.top, 12)
    .accessibilityAddTraits(.isHeader)
  }

  /// `남은 시간대 고르기`(보드 11): 아직 지나지 않은 첫 고를 자리로(없으면 첫 고를 자리). 고를 것이 없으면 단추도 없다
  @ViewBuilder
  private func remainingButton(_ sections: [TimelineSection], now: Date) -> some View {
    let choices = sections.flatMap { section in
      section.rows.flatMap { row in
        row.entries.filter(\.isChoice).map { (section.block, $0, row.endDate) }
      }
    }
    if let target = choices.first(where: { ($0.2 ?? .distantFuture) > now }) ?? choices.first {
      Button("남은 시간대 고르기") { choose(target.0, target.1) }
        .buttonStyle(.dearby(size: .large, fillsWidth: true))
        .accessibilityHint("전체 시간표의 그 시간으로 가요")
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.vertical, 8)
        .background(Color(.screenBackground))
    }
  }
}

// MARK: 행

private struct TimetableMineRowView: View {
  let row: TimetableMineRow
  let isNow: Bool
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  let isFirstRow: Bool
  let isLastRow: Bool
  let open: (TimetableItem) -> Void
  let choose: (TimetableEntry) -> Void
  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .caption) private var timeWidth: CGFloat = 104

  var body: some View {
    Group {
      switch row.kind {
      case .gap(let minutes): gap(minutes)
      case .entries(let entries): sessions(entries)
      }
    }
    .background {
      if isNow {
        // 시안: 선택 면(`TealSoft`)이 시간 열 바깥 16 + 모서리 14
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(Color(.tealSoft))
          .padding(.vertical, 2)
          .padding(.horizontal, -16)
      }
    }
  }

  // MARK: 세션 행

  private func sessions(_ entries: [TimetableEntry]) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if row.isOverlap { overlapWarning }
      ForEach(entries.indices, id: \.self) { index in
        let entry = entries[index]
        line(
          entry,
          isFirst: isFirstRow && !row.isOverlap && index == 0,
          isLast: isLastRow && index == entries.count - 1)
      }
    }
  }

  /// 시각을 화면 읽기에 한 번에 읽히도록 카드 이름 앞에 붙인다: `진행 중, 10:50부터 11:30까지`
  private func spokenTime(_ entry: TimetableEntry) -> String {
    let range =
      [entry.start?.time.text, entry.end?.time.text].compactMap(\.self).joined(separator: "부터 ")
      + "까지"
    return isNow ? "진행 중, \(range)" : range
  }

  private func spoken(_ entry: TimetableEntry, _ parts: [String?]) -> String {
    ([spokenTime(entry)] + parts).compactMap(\.self).filter { !$0.isEmpty }.joined(
      separator: ", ")
  }

  private func time(_ entry: TimetableEntry) -> String {
    guard let start = entry.start, let end = entry.end else { return row.start.time.text }
    return TimetableLabels.dashRange(start, end)
  }

  @ViewBuilder
  private func line(_ entry: TimetableEntry, isFirst: Bool, isLast: Bool) -> some View {
    if entry.isChoice {
      choiceLine(entry, isFirst: isFirst, isLast: isLast)
    } else if let item = entry.item {
      itemLine(item, entry: entry, isFirst: isFirst, isLast: isLast)
    }
  }

  private var nowTag: some View {
    HStack(spacing: 3) {
      Image(systemName: "circle.inset.filled")
        .font(.caption2)
        .foregroundStyle(Color(.tealFill))
      Text("진행 중")
        .dearbyText(.microBold)
        .foregroundStyle(Color(.mintForeground))
    }
    .fixedSize()
  }

  private var overlapWarning: some View {
    TimetableDotRow(time: "", dot: .none, isFirst: isFirstRow, isLast: false) {
      Label {
        Text("같은 시간대에 세션이 겹쳐요")
      } icon: {
        Image(systemName: "exclamationmark.triangle.fill")
          .foregroundStyle(Color(.danger))
      }
      .dearbyText(.controlLabel)
      .foregroundStyle(Color(.textPrimary))
    } trailing: {
    }
  }

  /// 발표자 · 소속 · 장소(트랙은 알약이 말한다)
  private static func meta(_ item: TimetableItem) -> String {
    ActivityTimelineLabels.join([
      item.speakers.isEmpty ? nil : item.speakers.map(\.name).joined(separator: ", "),
      ActivityLabels.nonEmpty(item.speakers.first?.affiliation),
      ActivityLabels.nonEmpty(item.place?.name),
    ])
  }

  private func itemLine(_ item: TimetableItem, entry: TimetableEntry, isFirst: Bool, isLast: Bool)
    -> some View
  {
    let meta = Self.meta(item)
    let tracks = groups.flatMap(\.tracks).filter { item.trackIds.contains($0.id) }.map(\.name)
    let common = item.trackIds.isEmpty ? (ActivityLabels.nonEmpty(item.label) ?? "공통") : nil
    // swift-format-ignore: OnlyOneTrailingClosureArgument
    return TimetableDotRow(
      time: time(entry),
      dot: item.isBreak ? .hollow : item.picked ? .picked : .plain,
      isFirst: isFirst, isLast: isLast,
      action: item.isBreak ? nil : { open(item) },
      spoken: spoken(
        entry,
        item.isBreak
          ? ["쉬는 시간", item.title]
          : [
            tracks.isEmpty ? common : tracks.joined(separator: ", "), item.title, meta,
            item.picked ? "담음" : nil,
          ]),
      hint: "세션 상세를 열어요"
    ) {
      if isNow { nowTag }
      Text(item.isBreak ? "쉬는 시간 · \(item.title)" : item.title)
        .dearbyText(.innerTitle)
        .foregroundStyle(Color(item.isBreak ? .textSecondary : .textPrimary))
        .multilineTextAlignment(.leading)
      if !item.isBreak {
        TimetableItemCaption(item: item, groups: groups, text: meta)
      }
    } trailing: {
    }
    .accessibilityElement(children: item.isBreak ? .ignore : .contain)
    .accessibilityLabel(
      item.isBreak ? spoken(entry, ["쉬는 시간", item.title]) : "")
  }

  /// 고를 자리: 속 빈 점 + `아직 고르지 않았어요` + 개수 + `고르기 ›`
  private func choiceLine(_ entry: TimetableEntry, isFirst: Bool, isLast: Bool) -> some View {
    let count = TimetableLabels.choiceText(entry.count)
    // swift-format-ignore: OnlyOneTrailingClosureArgument
    return TimetableDotRow(
      time: time(entry), dot: .hollow, isFirst: isFirst, isLast: isLast,
      action: { choose(entry) },
      spoken: spoken(entry, ["아직 고르지 않았어요", count, "고르기"]),
      hint: "전체 시간표의 그 시간으로 가요"
    ) {
      Text("아직 고르지 않았어요")
        .dearbyText(.innerTitle)
        .foregroundStyle(Color(.textPrimary))
      HStack(spacing: 4) {
        Text(count)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
        Text("· 고르기").dearbyText(.controlLabel)
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
      }
      .foregroundStyle(Color.accentColor)
    } trailing: {
    }
    .accessibilityAddTraits(.isButton)
  }

  // MARK: 비는 시간

  private func gap(_ minutes: Int) -> some View {
    let text = TimetableMineRows.gapText(minutes)
    return TimetableDotRow(
      time: "", dot: .none, isFirst: false, isLast: false
    ) {
      HStack(spacing: 6) {
        Text(text)
          .dearbyText(.micro)
          .foregroundStyle(Color(.textSecondary))
        if isNow { nowTag }
      }
      .padding(.vertical, -2)
    } trailing: {
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(isNow ? "진행 중, \(text) 비어 있어요" : "\(text) 비어 있어요")
  }
}
