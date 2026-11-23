import SwiftUI

/// 시간표 격자(하루, 시안 Grid): 왼쪽 시간 열과 위 트랙 머리는 제자리에 두고 가운데를 가로 · 세로로 민다.
/// 가로는 격자의 묶음(`TimetableLabels.gridGroup`)의 항목이고, 항목은 `trackIds`의 열에 놓인다. 공통 항목과 쉬는 시간은 모든 열에 걸친다.
/// 세로는 시각에 비례하고(큰 글씨에서 함께 늘어난다) 왼쪽 시간 열에는 항목이 시작하는 시각을 적는다.
/// 위 머리는 가로 스크롤을 직접 받지 않고 본문의 가로 위치를 따라간다
struct TimetableGridView: View {
  let items: [TimetableItem]
  let group: ActivityTrackGroup<TrackChoiceTrack>
  /// 이 시각(분)으로 세로를 옮긴다(내 일정의 "고르기")
  var scrollTarget: Int?
  let open: (TimetableItem) -> Void

  @ScaledMetric(relativeTo: .body) private var perMinute: CGFloat = 1.7
  @ScaledMetric(relativeTo: .body) private var columnWidth: CGFloat = 156
  @ScaledMetric(relativeTo: .caption) private var timeWidth: CGFloat = 52
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var headerPosition = ScrollPosition(edge: .leading)
  @State private var bodyPosition = ScrollPosition(edge: .leading)

  private let gap: CGFloat = 6
  private static let radius: CGFloat = 14

  private var range: (start: Int, end: Int) {
    let start = items.map(\.start.minutes).min() ?? 0
    let end = items.map(\.end.minutes).max() ?? start + 60
    return (start, max(end, start + 30))
  }

  private var startTimes: [Int] { Array(Set(items.map(\.start.minutes))).sorted() }

  var body: some View {
    let range = range
    let height = CGFloat(range.end - range.start) * perMinute + 24
    let width = CGFloat(group.tracks.count) * columnWidth
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        Color.clear.frame(width: timeWidth, height: 1)
        ScrollView(.horizontal) {
          header.frame(width: width)
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(true)
        .scrollPosition($headerPosition)
      }
      .background(Color(.screenBackground))
      ScrollViewReader { proxy in
        ScrollView(.vertical) {
          HStack(alignment: .top, spacing: 0) {
            timeColumn(range: range, height: height)
            ScrollView(.horizontal) {
              grid(range: range, width: width, height: height)
            }
            .scrollIndicators(.hidden)
            .scrollPosition($bodyPosition)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
              geometry.contentOffset.x + geometry.contentInsets.leading
            } action: { _, x in
              headerPosition.scrollTo(x: x)
            }
          }
          .padding(.bottom, 24)
        }
        #if DEBUG
          // 가짜 상태에서 누르지 않고 가로 · 세로로 민 모습을 보려고: `DEARBY_FIXTURE_GRIDX` · `DEARBY_FIXTURE_GRIDY`(분)
          .task {
            try? await Task.sleep(for: .seconds(1))
            if let x = DebugFixtures.value("GRIDX").flatMap(Double.init) {
              bodyPosition.scrollTo(x: x)
            }
            if let minute = DebugFixtures.value("GRIDY").flatMap(Int.init) {
              proxy.scrollTo(Self.timeID(minute), anchor: .top)
            }
          }
        #endif
        .onChange(of: scrollTarget, initial: true) { _, target in
          guard let target else { return }
          Task {
            await Task.yield()
            // 열자마자 일어나는 자동 스크롤이라 동작 줄이기에서는 움직임 없이 바로 간다
            withAnimation(reduceMotion ? nil : .default) {
              proxy.scrollTo(Self.timeID(target), anchor: .top)
            }
          }
        }
      }
    }
  }

  // MARK: 머리 · 시간 열

  private var header: some View {
    HStack(spacing: 0) {
      ForEach(Array(group.tracks.enumerated()), id: \.element.id) { index, track in
        let style = TimetableTrackStyle.at(index)
        VStack(spacing: 0) {
          Text(track.name)
            .dearbyText(.controlLabel)
          if let hall = hall(of: track) {
            Text(hall)
              .dearbyText(.caption)
              .opacity(0.8)
          }
        }
        .foregroundStyle(style.ink)
        .lineLimit(1)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(style.face, in: .capsule)
        .padding(.horizontal, gap / 2)
        .frame(width: columnWidth)
        .accessibilityElement(children: .combine)
      }
    }
    .padding(.vertical, 8)
  }

  /// 그 트랙 항목의 장소 이름(머리의 `1홀`)
  private func hall(of track: TrackChoiceTrack) -> String? {
    items.first { $0.trackIds == [track.id] && $0.place?.name != nil }?.place?.name
  }

  private func timeColumn(range: (start: Int, end: Int), height: CGFloat) -> some View {
    ZStack(alignment: .topLeading) {
      Color.clear.frame(width: timeWidth, height: height)
      ForEach(startTimes, id: \.self) { minute in
        Text(Self.clock(minute))
          .dearbyText(.microBold)
          .monospacedDigit()
          .foregroundStyle(Color(.textSecondary))
          .frame(width: timeWidth - 8, alignment: .trailing)
          .offset(y: y(minute, range) + gap / 2 + 6)
          .id(Self.timeID(minute))
          .accessibilityHidden(true)
      }
    }
  }

  // MARK: 격자

  private func grid(range: (start: Int, end: Int), width: CGFloat, height: CGFloat) -> some View {
    ZStack(alignment: .topLeading) {
      Color.clear.frame(width: width, height: height)
      // 트랙에 항목이 없는 시간대(다른 트랙에는 있는 때)는 옅은 둥근 면
      ForEach(emptySlots) { slot in
        RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
          .fill(Color(.groupFill).opacity(0.6))
          .frame(
            width: columnWidth - gap,
            height: max(CGFloat(slot.end - slot.start) * perMinute - gap, 0)
          )
          .offset(
            x: CGFloat(slot.column) * columnWidth + gap / 2,
            y: y(slot.start, range) + gap / 2
          )
          .accessibilityHidden(true)
      }
      ForEach(placements) { placement in
        let item = placement.item
        Button {
          open(item)
        } label: {
          if item.isBreak {
            TimetableGridBreak(item: item, columns: group.tracks.count, columnWidth: columnWidth)
          } else {
            TimetableGridCell(
              item: item, tracks: placement.tracks, groups: [group],
              isWide: placement.span > 1)
          }
        }
        .buttonStyle(.dearbyPress(cornerRadius: Self.radius))
        .frame(
          width: CGFloat(placement.span) * columnWidth - gap,
          height: max(CGFloat(item.end.minutes - item.start.minutes) * perMinute - gap, 28)
        )
        .offset(
          x: CGFloat(placement.column) * columnWidth + gap / 2,
          y: y(item.start.minutes, range) + gap / 2)
      }
    }
  }

  private struct EmptySlot: Identifiable {
    let column: Int
    let start: Int
    let end: Int

    var id: String { "\(column)-\(start)" }
  }

  /// 다른 트랙에는 항목이 있는데 이 트랙에는 없는 시간대(항목의 시작 · 끝으로 자른 구간을 이어 붙인다)
  private var emptySlots: [EmptySlot] {
    let columns = group.tracks.count
    let covers: [(item: TimetableItem, columns: Set<Int>)] = items.map { item in
      let own = group.tracks.indices.filter { item.trackIds.contains(group.tracks[$0].id) }
      return (item, item.isBreak || own.isEmpty ? Set(0..<columns) : Set(own))
    }
    let points = Array(Set(items.flatMap { [$0.start.minutes, $0.end.minutes] })).sorted()
    var slots: [EmptySlot] = []
    var open: [Int: Int] = [:]
    for (a, b) in zip(points, points.dropFirst()) {
      let covered = covers.filter { $0.item.start.minutes < b && $0.item.end.minutes > a }
      let used = covered.reduce(into: Set<Int>()) { $0.formUnion($1.columns) }
      for column in 0..<columns {
        let isEmpty = !used.isEmpty && !used.contains(column)
        if isEmpty {
          open[column] = open[column] ?? a
        } else if let from = open.removeValue(forKey: column) {
          slots.append(EmptySlot(column: column, start: from, end: a))
        }
      }
    }
    if let last = points.last {
      for (column, from) in open { slots.append(EmptySlot(column: column, start: from, end: last)) }
    }
    return slots
  }

  private func y(_ minute: Int, _ range: (start: Int, end: Int)) -> CGFloat {
    CGFloat(minute - range.start) * perMinute
  }

  private struct Placement: Identifiable {
    let item: TimetableItem
    let column: Int
    let span: Int
    /// 이 칸이 걸친 트랙(열 순서, 공통 항목 · 쉬는 시간은 비어 있다)
    var tracks: [Int] = []

    var id: String { "\(item.id)-\(column)" }
  }

  /// 항목의 칸: 대상의 열이 이어지면 한 칸으로 걸치고, 떨어져 있으면 열마다 칸 하나. 대상이 이 묶음에 없으면(공통 · 쉬는 시간) 모든 열
  private var placements: [Placement] {
    let all = group.tracks.count
    return items.flatMap { item -> [Placement] in
      let columns = group.tracks.indices.filter { item.trackIds.contains(group.tracks[$0].id) }
      // 쉬는 시간은 모든 열에 걸친 띠 하나(열마다 가운데 글이 있어 가로로 밀어도 보인다)
      if item.isBreak {
        return [Placement(item: item, column: 0, span: all)]
      }
      if columns.isEmpty { return [Placement(item: item, column: 0, span: all)] }
      var runs: [Placement] = []
      var start = columns[0]
      var previous = columns[0]
      for column in columns.dropFirst() + [Int.max] {
        if column != previous + 1 {
          runs.append(
            Placement(
              item: item, column: start, span: previous - start + 1,
              tracks: Array(start...previous)))
          start = column
        }
        previous = column
      }
      return runs
    }
  }

  private static func clock(_ minute: Int) -> String {
    String(format: "%02d:%02d", (minute / 60) % 24, minute % 60)
  }

  static func timeID(_ minute: Int) -> String { "grid-time-\(minute)" }
}

/// 쉬는 시간 · 식사: 모든 트랙에 걸친 옅은 띠. 열마다 가운데에 이름과 시간을 적어 가로로 밀어도 보인다
private struct TimetableGridBreak: View {
  let item: TimetableItem
  let columns: Int
  let columnWidth: CGFloat

  var body: some View {
    HStack(spacing: 0) {
      ForEach(0..<columns, id: \.self) { _ in
        VStack(spacing: 0) {
          Text(item.title)
            .dearbyText(.controlLabel)
          Text(TimetableLabels.timeRange(item.start, item.end))
            .dearbyText(.micro)
            .monospacedDigit()
        }
        .lineLimit(1)
        .frame(width: columnWidth)
      }
    }
    .foregroundStyle(Color(.textSecondary))
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(
      Color(.groupFill), in: .rect(cornerRadius: 14, style: .continuous)
    )
    .clipShape(.rect(cornerRadius: 14, style: .continuous))
    .contentShape(.rect(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("쉬는 시간, \(item.title), \(TimetableLabels.timeRange(item.start, item.end))")
  }
}

/// 격자의 칸 하나: 테두리 없는 둥근 카드(모서리 14). 위에서 아래로 알약 줄(트랙 · `KEYNOTE` · 분야 둘까지) → 제목(굵게) → 발표자(옅게).
/// 칸이 낮으면 발표자 → 분야 → 알약 순으로 뺀다. 담은 항목은 민트 면에 청록 선 · 체크 · `담음`이라 색만으로 구분하지 않는다
private struct TimetableGridCell: View {
  let item: TimetableItem
  let tracks: [Int]
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  let isWide: Bool

  private var group: ActivityTrackGroup<TrackChoiceTrack>? { groups.first }

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
    ViewThatFits(in: .vertical) {
      content(pills: true, tags: true, speaker: true)
      content(pills: true, tags: true, speaker: false)
      content(pills: true, tags: false, speaker: false)
      content(pills: false, tags: false, speaker: false)
    }
    .padding(8)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    // 넘치는 글은 칸에서 자르고, 면의 그림자는 자르지 않는다
    .clipShape(shape)
    .background {
      shape
        .fill(Color(item.picked ? .mintSolid : .card))
        .shadow(color: Color(.cardShadow), radius: 7, y: 2)
    }
    .overlay {
      if item.picked { shape.strokeBorder(Color(.tealFill), lineWidth: 1.5) }
    }
    .contentShape(shape)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
  }

  private func content(pills: Bool, tags: Bool, speaker: Bool) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      if pills { pillRow(tags: tags) }
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text(item.title)
          .dearbyText(.controlLabel)
          .foregroundStyle(Color(.textPrimary))
          .multilineTextAlignment(.leading)
          .lineLimit(3)
          .fixedSize(horizontal: false, vertical: true)
        if item.picked {
          Image(systemName: "checkmark.circle.fill")
            .font(.footnote)
            .foregroundStyle(Color(.tealFill))
            .accessibilityHidden(true)
        }
      }
      if speaker, let line = speakerLine {
        Text(line)
          .dearbyText(.micro)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(2)
          .multilineTextAlignment(.leading)
      }
    }
    .frame(maxWidth: .infinity, alignment: .topLeading)
  }

  private func pillRow(tags: Bool) -> some View {
    WrappingHStack(spacing: 4) {
      ForEach(tracks, id: \.self) { index in
        if let track = group?.tracks[safe: index] {
          TimetableTrackPill(text: track.name, style: .at(index))
        }
      }
      if tracks.isEmpty || isWide, let label = commonLabel {
        TimetableTrackPill(text: label, style: .common)
      }
      if tags {
        ForEach(Array(item.tags.prefix(2)), id: \.self) { tag in
          Text(tag)
            .dearbyText(.micro)
            .foregroundStyle(Color(.textSecondary))
            .lineLimit(1)
        }
      }
    }
  }

  private var commonLabel: String? {
    item.trackIds.isEmpty || isWide ? (ActivityLabels.nonEmpty(item.label) ?? "공통") : nil
  }

  private var speakerLine: String? {
    let text = ActivityTimelineLabels.join([
      item.speakers.isEmpty ? nil : item.speakers.map(\.name).joined(separator: ", "),
      ActivityLabels.nonEmpty(item.speakers.first?.affiliation),
    ])
    return text.isEmpty ? nil : text
  }

  private var spoken: String {
    let time = TimetableLabels.timeRange(item.start, item.end)
    let target = tracks.compactMap { group?.tracks[safe: $0]?.name }.joined(separator: ", ")
    let speakers = item.speakers.map(\.name).joined(separator: ", ")
    let parts = [
      item.title, time, ActivityLabels.nonEmpty(target) ?? commonLabel,
      ActivityLabels.nonEmpty(speakers), item.picked ? "담음" : nil,
    ]
    return parts.compactMap(\.self).joined(separator: ", ")
  }
}

extension Array {
  fileprivate subscript(safe index: Int) -> Element? {
    indices.contains(index) ? self[index] : nil
  }
}
