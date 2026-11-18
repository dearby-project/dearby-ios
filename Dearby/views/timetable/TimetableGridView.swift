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
      .overlay(alignment: .bottom) { Rectangle().fill(Color(.divider)).frame(height: 0.5) }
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
      ForEach(group.tracks) { track in
        VStack(alignment: .leading, spacing: 2) {
          Text(track.name)
            .dearbyText(.controlLabel)
            .foregroundStyle(Color(.textPrimary))
          if let hall = hall(of: track) {
            Text(hall)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
          }
        }
        .lineLimit(1)
        .padding(.horizontal, gap)
        .padding(.vertical, 10)
        .frame(width: columnWidth, alignment: .leading)
        .accessibilityElement(children: .combine)
      }
    }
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
          .dearbyText(.caption)
          .monospacedDigit()
          .foregroundStyle(Color(.textSecondary))
          .frame(width: timeWidth - 8, alignment: .trailing)
          .offset(y: y(minute, range) - 2)
          .id(Self.timeID(minute))
          .accessibilityHidden(true)
      }
    }
  }

  // MARK: 격자

  private func grid(range: (start: Int, end: Int), width: CGFloat, height: CGFloat) -> some View {
    ZStack(alignment: .topLeading) {
      Color.clear.frame(width: width, height: height)
      ForEach(startTimes, id: \.self) { minute in
        Rectangle()
          .fill(Color(.divider))
          .frame(width: width, height: 0.5)
          .offset(y: y(minute, range))
      }
      ForEach(placements) { placement in
        let item = placement.item
        Button {
          open(item)
        } label: {
          TimetableGridCell(item: item, isWide: placement.span > 1)
        }
        .buttonStyle(.dearbyPress)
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

  private func y(_ minute: Int, _ range: (start: Int, end: Int)) -> CGFloat {
    CGFloat(minute - range.start) * perMinute
  }

  private struct Placement: Identifiable {
    let item: TimetableItem
    let column: Int
    let span: Int

    var id: String { "\(item.id)-\(column)" }
  }

  /// 항목의 칸: 대상의 열이 이어지면 한 칸으로 걸치고, 떨어져 있으면 열마다 칸 하나. 대상이 이 묶음에 없으면(공통 · 쉬는 시간) 모든 열
  private var placements: [Placement] {
    let all = group.tracks.count
    return items.flatMap { item -> [Placement] in
      let columns = group.tracks.indices.filter { item.trackIds.contains(group.tracks[$0].id) }
      // 쉬는 시간은 열마다 칸을 둬서 가로로 밀어도 글이 보인다
      if item.isBreak {
        return (0..<all).map { Placement(item: item, column: $0, span: 1) }
      }
      if columns.isEmpty { return [Placement(item: item, column: 0, span: all)] }
      var runs: [Placement] = []
      var start = columns[0]
      var previous = columns[0]
      for column in columns.dropFirst() + [Int.max] {
        if column != previous + 1 {
          runs.append(Placement(item: item, column: start, span: previous - start + 1))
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

/// 격자의 칸 하나. 담은 항목은 민트 면에 청록 선과 `담음`, 쉬는 시간은 선만 있는 칸에 `쉬는 시간 · 12:30 ~ 13:50`
private struct TimetableGridCell: View {
  let item: TimetableItem
  let isWide: Bool

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
    Group {
      if item.isBreak {
        Text("쉬는 시간\n\(TimetableLabels.timeRange(item.start, item.end))")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .padding(.horizontal, 12)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
          .overlay {
            shape.strokeBorder(Color(.divider), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
          }
      } else {
        VStack(alignment: .leading, spacing: 3) {
          Text(item.title)
            .dearbyText(.controlLabel)
            .foregroundStyle(Color(.textPrimary))
            .multilineTextAlignment(.leading)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
          if let meta = metaLine {
            Text(meta)
              .dearbyText(.micro)
              .foregroundStyle(Color(item.picked ? .mintForeground : .textSecondary))
              .lineLimit(1)
          }
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // 넘치는 글은 칸에서 자르고, 면의 그림자(시안 세션 카드 `0 2 14`)는 자르지 않는다
        .clipShape(shape)
        .background {
          shape
            .fill(Color(item.picked ? .mintSolid : .card))
            .shadow(color: Color(.cardShadow), radius: 7, y: 2)
        }
        .overlay {
          shape.strokeBorder(
            item.picked ? Color(.tealFill) : Color(.cardBorder), lineWidth: item.picked ? 1.5 : 0.5)
        }
      }
    }
    .contentShape(shape)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
  }

  private var metaLine: String? {
    let speakers = item.speakers.map(\.name).joined(separator: ", ")
    let parts = [
      isWide ? (ActivityLabels.nonEmpty(item.label) ?? "공통") : nil,
      speakers.isEmpty ? nil : speakers,
      item.picked ? "담음" : nil,
    ]
    let text = ActivityTimelineLabels.join(parts)
    return text.isEmpty ? nil : text
  }

  private var spoken: String {
    let time = TimetableLabels.timeRange(item.start, item.end)
    if item.isBreak { return "쉬는 시간, \(time)" }
    return [item.title, time, metaLine].compactMap(\.self).joined(separator: ", ")
  }
}
