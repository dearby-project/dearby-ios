import SwiftUI

/// 내 일정(서버 "내 일정"의 `blocks`)의 타임라인(시안 NT7 ⑫ + 보드 11): 전체 시간마다 한 줄기로 위에서 아래로 시간순이다.
/// 왼쪽 시간 열(시작 굵게 · 끝 보조색)과 오른쪽 카드:
/// * 내가 담은 세션과 내 트랙의 세션: 흰 카드(트랙 칩 · 태그 · 제목 · 발표자 · 장소). 누르면 항목 시트
/// * 공통 세션(대상 트랙이 없는 항목): 청록 채움 띠. 쉬는 시간: 흰 띠(누를 수 없음)
/// * 고를 것이 남은 시간대(`CHOICE`): 점선 `아직 고르지 않았어요 · 고르기 ›`(제목 없이 개수만). 누르면 전체의 그 시간으로
/// * 담은 항목끼리 겹치면 한 행에 쌓고 위에 `같은 시간대에 세션이 겹쳐요`
/// * 줄 사이에 5분 넘게 비면 얇은 간격 행(`10분`)
/// * 지금(오늘이고 시각이 행 안)인 행은 민트 띠 + 시간 열 `진행 중`이고 처음에 그 행으로 스크롤한다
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
              row: row, isNow: row.contains(now), groups: groups, open: open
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
  let open: (TimetableItem) -> Void
  let choose: (TimetableEntry) -> Void
  @Environment(\.dynamicTypeSize) private var typeSize
  @ScaledMetric(relativeTo: .caption) private var timeWidth: CGFloat = 56

  private static let radius = DearbyRadius.control

  var body: some View {
    Group {
      switch row.kind {
      case .gap(let minutes): gap(minutes)
      case .entries(let entries): sessions(entries)
      }
    }
    .background {
      if isNow {
        // 시안: 선택 면(`TealSoft`)이 시간 열 바깥 16 + 모서리 14, 위아래는 행 여백의 절반만큼 안쪽까지
        RoundedRectangle(cornerRadius: 14, style: .continuous)
          .fill(Color(.tealSoft))
          .padding(.vertical, 6)
          .padding(.horizontal, -16)
      }
    }
  }

  // MARK: 세션 행

  private func sessions(_ entries: [TimetableEntry]) -> some View {
    let stacked = typeSize.isAccessibilitySize
    let cards = VStack(alignment: .leading, spacing: 8) {
      if row.isOverlap { overlapWarning }
      ForEach(entries.indices, id: \.self) { card(entries[$0]) }
    }
    return Group {
      if stacked {
        // 아주 큰 글씨에서는 시간 열이 카드 폭을 갉아먹으니 카드 위에 한 줄로 둔다
        VStack(alignment: .leading, spacing: 8) {
          timeColumn(inline: true)
          cards
        }
      } else {
        HStack(alignment: .top, spacing: 12) {
          timeColumn(inline: false).frame(width: timeWidth, alignment: .leading)
          cards
        }
      }
    }
    .padding(.vertical, 12)
    .overlay(alignment: .top) { Rectangle().fill(Color(.divider)).frame(height: 0.5) }
  }

  private func timeColumn(inline: Bool) -> some View {
    let start = Text(row.start.time.text)
      .dearbyText(.controlLabel)
      .foregroundStyle(Color(.textPrimary))
    let end = Text(row.end.time.text)
      .dearbyText(.microSemibold)
      .foregroundStyle(Color(.textSecondary))
    return Group {
      if inline {
        HStack(spacing: 6) {
          start
          end
          if isNow { nowTag }
        }
      } else {
        VStack(alignment: .leading, spacing: 0) {
          start
          end
          if isNow { nowTag.padding(.top, 6) }
        }
        .padding(.top, 4)
      }
    }
    .monospacedDigit()
    .accessibilityHidden(true)
  }

  /// 시간 열의 `진행 중`: 청록 꽉 찬 원 + 고리 글리프 + 12/700 글자(민트 면 위 청록 글자는 `MintForeground`)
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
    Label {
      Text("같은 시간대에 세션이 겹쳐요")
    } icon: {
      Image(systemName: "exclamationmark.triangle.fill")
        .foregroundStyle(Color(.danger))
    }
    .dearbyText(.controlLabel)
    .foregroundStyle(Color(.textPrimary))
    .padding(.horizontal, 10)
    .padding(.vertical, 6)
    .background(
      Color(.danger).opacity(0.08), in: .rect(cornerRadius: Self.radius, style: .continuous))
  }

  // MARK: 카드

  @ViewBuilder
  private func card(_ entry: TimetableEntry) -> some View {
    if entry.isChoice {
      choiceCard(entry)
    } else if let item = entry.item {
      if item.isBreak {
        breakBand(item, entry: entry)
      } else if item.trackIds.isEmpty {
        commonBand(item, entry: entry)
      } else {
        sessionCard(item, entry: entry)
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

  private func shape() -> RoundedRectangle {
    RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
  }

  /// 흰 면 카드: 트랙 칩 + 분야 태그 → 제목 15/600 → 발표자 · 소속 · 장소. 담은 세션은 오른쪽 위 체크
  private func sessionCard(_ item: TimetableItem, entry: TimetableEntry) -> some View {
    let tracks = groups.flatMap(\.tracks).filter { item.trackIds.contains($0.id) }.map(\.name)
    let tags = Array(item.tags.prefix(2))
    let meta = Self.meta(item)
    return Button {
      open(item)
    } label: {
      HStack(alignment: .top, spacing: 8) {
        VStack(alignment: .leading, spacing: 6) {
          if !tracks.isEmpty || !tags.isEmpty {
            WrappingHStack(spacing: 6) {
              ForEach(tracks, id: \.self) { DearbyBadge($0, kind: .mint) }
              ForEach(tags, id: \.self) { DearbyBadge($0, kind: .muted) }
            }
          }
          Text(item.title)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .multilineTextAlignment(.leading)
            .lineLimit(3)
          if !meta.isEmpty {
            Text(meta)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .multilineTextAlignment(.leading)
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if item.picked {
          // 시간표에 담는 표시는 체크 모양이다(2026-11-17 결정)
          Image(systemName: "checkmark.circle.fill")
            .foregroundStyle(Color(.tealFill))
            .accessibilityHidden(true)
        }
      }
      .padding(12)
      .dearbyCardSurface(cornerRadius: Self.radius)
      .contentShape(shape())
    }
    .buttonStyle(.dearbyPress(cornerRadius: Self.radius))
    .accessibilityLabel(
      spoken(
        entry,
        [
          tracks.isEmpty ? nil : tracks.joined(separator: ", "), item.title, meta,
          item.picked ? "담음" : nil,
        ])
    )
    .accessibilityHint("세션 상세를 열어요")
  }

  /// 발표자 · 소속 · 장소(트랙은 칩이 말한다)
  private static func meta(_ item: TimetableItem) -> String {
    ActivityTimelineLabels.join([
      item.speakers.isEmpty ? nil : item.speakers.map(\.name).joined(separator: ", "),
      ActivityLabels.nonEmpty(item.speakers.first?.affiliation),
      ActivityLabels.nonEmpty(item.place?.name),
    ])
  }

  /// 공통 세션 띠: 청록 채움 + 흰 글자(대상 트랙이 없는 항목: 기조연설 · 전체 OT). 표시 이름(`KEYNOTE`)과 장소를 둘째 줄에
  private func commonBand(_ item: TimetableItem, entry: TimetableEntry) -> some View {
    let sub = ActivityTimelineLabels.join([
      ActivityLabels.nonEmpty(item.label), ActivityLabels.nonEmpty(item.place?.name),
    ])
    return Button {
      open(item)
    } label: {
      VStack(alignment: .leading, spacing: 2) {
        Text(item.title)
          .dearbyText(.innerTitle)
          .multilineTextAlignment(.leading)
        if !sub.isEmpty {
          Text(sub)
            .dearbyText(.caption)
            .multilineTextAlignment(.leading)
        }
      }
      .foregroundStyle(.white)
      .padding(.horizontal, 12)
      .padding(.vertical, 10)
      .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
      .dearbyCardSurface(cornerRadius: Self.radius, fill: Color(.tealFill))
      .contentShape(shape())
    }
    .buttonStyle(.dearbyPress(cornerRadius: Self.radius))
    .accessibilityLabel(spoken(entry, ["공통", item.title, sub]))
    .accessibilityHint("세션 상세를 열어요")
  }

  /// 쉬는 시간 띠: 흰 면 + 보조색 글자. 제목과 시각만 있어 누를 수 없다
  private func breakBand(_ item: TimetableItem, entry: TimetableEntry) -> some View {
    Text("쉬는 시간 · \(item.title)")
      .dearbyText(.controlLabel)
      .foregroundStyle(Color(.textSecondary))
      .multilineTextAlignment(.center)
      .padding(.horizontal, 12)
      .padding(.vertical, 8)
      .frame(maxWidth: .infinity, minHeight: 36)
      .dearbyCardSurface(cornerRadius: Self.radius)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(spoken(entry, ["쉬는 시간", item.title]))
  }

  /// 고를 자리(보드 11 · 시안 `gapc`): 점선 테두리 + 옅은 청록 면, `아직 고르지 않았어요` + 개수 + `고르기 ›`
  private func choiceCard(_ entry: TimetableEntry) -> some View {
    let count = TimetableLabels.choiceText(entry.count)
    return Button {
      choose(entry)
    } label: {
      HStack(spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
          Text("아직 고르지 않았어요")
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
          Text(count)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        HStack(spacing: 2) {
          Text("고르기").dearbyText(.controlLabel)
          Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
        }
        .foregroundStyle(Color.accentColor)
      }
      .padding(12)
      .frame(minHeight: 56)
      .background {
        shape().fill(Color(.tealFill).opacity(0.05))
      }
      .overlay {
        shape().strokeBorder(
          Color(.tealFill).opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
      }
      .contentShape(shape())
    }
    .buttonStyle(.dearbyPress(cornerRadius: Self.radius))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken(entry, ["아직 고르지 않았어요", count, "고르기"]))
    .accessibilityHint("전체 시간표의 그 시간으로 가요")
    .accessibilityAddTraits(.isButton)
  }

  // MARK: 비는 시간

  private func gap(_ minutes: Int) -> some View {
    let text = TimetableMineRows.gapText(minutes)
    return HStack(alignment: .top, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        Text(text)
          .dearbyText(.micro)
          .foregroundStyle(Color(.textSecondary))
        if isNow { nowTag }
      }
      .frame(width: typeSize.isAccessibilitySize ? nil : timeWidth, alignment: .leading)
      Spacer(minLength: 0)
    }
    .padding(.vertical, 8)
    .frame(minHeight: 24)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(isNow ? "진행 중, \(text) 비어 있어요" : "\(text) 비어 있어요")
  }
}
