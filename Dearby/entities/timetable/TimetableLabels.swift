import Foundation

/// 시간표 화면의 글(시각 범위 · 줄의 메타 · 격자의 가로)
nonisolated enum TimetableLabels {
  /// `10:00 ~ 10:40`. 다음 날로 넘어가면 끝에 `(다음 날)`
  static func timeRange(_ start: TimetableMoment, _ end: TimetableMoment) -> String {
    let tail = end.day > start.day ? " (다음 날)" : ""
    return "\(start.time.text) ~ \(end.time.text)\(tail)"
  }

  /// 목록 줄의 시각: `13:00 – 13:30`
  static func dashRange(_ start: TimetableMoment, _ end: TimetableMoment) -> String {
    "\(start.time.text) – \(end.time.text)"
  }

  /// 날짜가 있는 칸의 시각 범위. 시각을 모르면 날짜만
  static func momentRange(_ from: ActivityMoment?, _ to: ActivityMoment?) -> String? {
    guard let from else { return nil }
    guard let start = from.time else { return nil }
    guard let end = to?.time else { return start.text }
    return "\(start.text) ~ \(end.text)"
  }

  /// 격자의 가로가 되는 구분: 항목의 대상에 가장 많이 쓰인 묶음. 쓰인 묶음이 없으면 nil(격자 없이 목록)
  static func gridGroup(
    _ groups: [ActivityTrackGroup<TrackChoiceTrack>], items: [TimetableItem]
  ) -> ActivityTrackGroup<TrackChoiceTrack>? {
    let used = groups.map { group in
      let ids = Set(group.tracks.map(\.id))
      return (group, items.count { !ids.isDisjoint(with: $0.trackIds) })
    }
    guard let best = used.max(by: { $0.1 < $1.1 }), best.1 > 0, best.0.tracks.count > 1 else {
      return nil
    }
    return best.0
  }

  /// 항목의 대상 이름(묶음 순서). 공통 항목은 `label`, 없으면 `공통`
  static func targetText(
    _ item: TimetableItem, groups: [ActivityTrackGroup<TrackChoiceTrack>]
  ) -> String? {
    if item.isBreak { return nil }
    let names = groups.flatMap(\.tracks).filter { item.trackIds.contains($0.id) }.map(\.name)
    if names.isEmpty {
      // 구분 이름을 모르는 곳(내 시간표 · 오늘 카드)에서는 대상 줄을 비운다
      return item.trackIds.isEmpty ? (ActivityLabels.nonEmpty(item.label) ?? "공통") : nil
    }
    return names.joined(separator: " · ")
  }

  /// 줄의 메타: 대상 · 장소 · 발표자
  static func meta(_ item: TimetableItem, groups: [ActivityTrackGroup<TrackChoiceTrack>])
    -> String
  {
    ActivityTimelineLabels.join([
      targetText(item, groups: groups),
      ActivityLabels.nonEmpty(item.place?.name),
      item.speakers.isEmpty ? nil : item.speakers.map(\.name).joined(separator: ", "),
    ])
  }

  /// 고를 것이 남은 시간대의 줄(제목은 보이지 않는다: 계약 "고르는 화면이 아닌 곳에서는 고를 항목의 제목을 보이지 않는다")
  static func choiceText(_ count: Int?) -> String {
    "고를 항목 \(count ?? 0)개"
  }
}
