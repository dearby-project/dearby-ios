import Foundation

/// 내 일정 타임라인의 한 행: 시각 하나에 세션 줄(겹치면 여럿) 또는 세션 사이의 빈 시간.
/// 행의 값은 모두 서버가 준 칸(`TimetableEntry`)의 시각에서 계산하고, 서버에 없는 값은 만들지 않는다
nonisolated struct TimetableMineRow: Identifiable, Hashable, Sendable {
  enum Kind: Hashable, Sendable {
    /// 세션 줄. 둘 이상이면 내가 담은 항목끼리 시간이 겹친다(서버 `overlapping`)
    case entries([TimetableEntry])
    /// 앞뒤 줄 사이에 비는 시간(분)
    case gap(minutes: Int)
  }

  let id: String
  let kind: Kind
  let start: TimetableMoment
  let end: TimetableMoment
  /// 날짜가 있는 시작 · 끝(지금이 이 행인지 가릴 때만 쓴다). 날짜를 모르면 nil
  let startDate: Date?
  let endDate: Date?

  var entries: [TimetableEntry] {
    if case .entries(let entries) = kind { return entries }
    return []
  }

  var isOverlap: Bool { entries.count > 1 }

  /// 이 순간이 행의 시간 안인가(시작 포함, 끝 제외)
  func contains(_ now: Date) -> Bool {
    guard let startDate, let endDate else { return false }
    return startDate <= now && now < endDate
  }
}

nonisolated enum TimetableMineRows {
  /// 비는 시간을 행으로 보일 가장 짧은 길이(분). 이보다 짧은 틈은 줄 사이 여백으로 둔다
  static let minimumGapMinutes = 5

  /// `idPrefix`는 줄기가 여럿일 때 행 이름이 겹치지 않게 붙인다.
  /// 칸을 시작 순서로 놓고, 겹친 칸은 한 행으로 묶고, 행 사이에 비는 시간을 끼운다
  static func rows(_ entries: [TimetableEntry], idPrefix: String = "") -> [TimetableMineRow] {
    let sorted = entries.enumerated()
      .compactMap { index, entry in entry.start.map { (index, entry, $0) } }
      .sorted { ($0.2.minutes, $0.0) < ($1.2.minutes, $1.0) }
    var groups: [[TimetableEntry]] = []
    var groupEnd = 0
    for (_, entry, start) in sorted {
      let end = entry.end?.minutes ?? start.minutes
      if let last = groups.last?.last, last.overlapping == true, entry.overlapping == true,
        start.minutes < groupEnd
      {
        groups[groups.count - 1].append(entry)
        groupEnd = max(groupEnd, end)
      } else {
        groups.append([entry])
        groupEnd = end
      }
    }
    var rows: [TimetableMineRow] = []
    for (index, group) in groups.enumerated() {
      let row = sessionRow(group, index: index, idPrefix: idPrefix)
      if let previous = rows.last {
        let gap = row.start.minutes - previous.end.minutes
        if gap >= minimumGapMinutes {
          rows.append(
            TimetableMineRow(
              id: "\(idPrefix)gap-\(previous.end.minutes)", kind: .gap(minutes: gap),
              start: previous.end, end: row.start,
              startDate: previous.endDate, endDate: row.startDate))
        }
      }
      rows.append(row)
    }
    return rows
  }

  private static func sessionRow(_ group: [TimetableEntry], index: Int, idPrefix: String)
    -> TimetableMineRow
  {
    // 호출하는 쪽에서 시작이 있는 칸만 모은다
    let start = group.compactMap(\.start).min { $0.minutes < $1.minutes } ?? group[0].start!
    let end = group.compactMap(\.end).max { $0.minutes < $1.minutes } ?? start
    let first = group.first { $0.start == start } ?? group[0]
    let last = group.first { $0.end == end } ?? group[0]
    return TimetableMineRow(
      id: "\(idPrefix)row-\(index)-\(start.minutes)", kind: .entries(group), start: start, end: end,
      startDate: first.startAt.flatMap { date($0) }, endDate: last.endAt.flatMap { date($0) })
  }

  private static func date(_ moment: ActivityMoment) -> Date? {
    moment.time.map { moment.day.date(at: $0) }
  }

  /// `10분` · `1시간 20분`
  static func gapText(_ minutes: Int) -> String {
    let hours = minutes / 60
    let rest = minutes % 60
    if hours == 0 { return "\(rest)분" }
    return rest == 0 ? "\(hours)시간" : "\(hours)시간 \(rest)분"
  }
}

/// 타임라인이 "지금"으로 쓰는 시각. Debug 가짜 상태에서는 `DEARBY_FIXTURE_NOW=2026-11-19T14:32`로 고정한다
nonisolated enum TimetableClock {
  static func now(_ date: Date = .now) -> Date {
    #if DEBUG
      let parts = DebugFixtures.value("NOW")?.split(separator: "T").map(String.init) ?? []
      if parts.count == 2, let day = CalendarDay(isoDate: parts[0]),
        let time = ClockTime(text: parts[1])
      {
        return day.date(at: time)
      }
    #endif
    return date
  }
}
