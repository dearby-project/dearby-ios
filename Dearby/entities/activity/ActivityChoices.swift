import Foundation

/// 구분(캠퍼스 · 트랙)의 "표시 규칙"(서버 activity.md "표시 규칙(고르기 전·일부만 고름)"): 고르지 않은 묶음이 바꿀 수 있는 칸은
/// 값을 나열하지 않고 어떤 묶음을 골라야 볼 수 있는지 안내한다. 안내하는 묶음(남은 묶음)은 그 칸을 덮어쓰는 항목이 있는 묶음 가운데
/// 아직 고르지 않았고, 묶음 순서상 뒤에서 고른 항목이 그 칸을 이미 덮어쓰지 않은 묶음이다(그러면 앞 묶음을 무엇으로 골라도 값이 같다).
/// 더하는 일정은 모두 붙으므로 그것을 가진 묶음은 고르지 않았으면 늘 남는다. 남은 묶음이 없는 칸은 해석된 값(`Activity.resolved`)을 보인다.
/// `chosen`은 고른 항목 id다
nonisolated enum ActivityChoices {
  /// 항목이 덮어쓸 수 있는 칸(일정 제외). 필수와 우대는 따로 센다
  enum Field: Sendable {
    case place, eligibility, preferredEligibility, fee, benefits, period
  }

  /// 그 칸의 남은 묶음 이름(묶음 순서)
  static func groupsChanging(_ activity: Activity, _ field: Field, chosen: Set<String> = [])
    -> [String]
  {
    remaining(activity, chosen) { track in
      let overrides = track.overrides
      return switch field {
      case .place: overrides.place != nil
      case .eligibility: overrides.eligibility != nil
      case .preferredEligibility: overrides.preferredEligibility != nil
      case .fee: overrides.fee != nil
      case .benefits: overrides.benefits != nil
      case .period: overrides.period != nil
      }
    }
  }

  /// 그 기본 일정 자리의 남은 묶음 이름
  static func groupsReplacing(_ activity: Activity, scheduleID: String, chosen: Set<String> = [])
    -> [String]
  {
    remaining(activity, chosen) { !$0.overrides.replacing(scheduleID).isEmpty }
  }

  /// 더하는 일정을 가진 항목이 있는데 아직 고르지 않은 묶음의 이름
  static func groupsAdding(_ activity: Activity, chosen: Set<String> = []) -> [String] {
    activity.trackGroups.filter { group in
      !group.tracks.contains { chosen.contains($0.id) }
        && group.tracks.contains {
          $0.overrides.schedules.contains { $0.replacesScheduleId == nil }
        }
    }.map(\.name)
  }

  private static func remaining(
    _ activity: Activity, _ chosen: Set<String>, changes: (ActivityTrack) -> Bool
  ) -> [String] {
    let groups = activity.trackGroups
    let picked = groups.map { group in group.tracks.first { chosen.contains($0.id) } }
    return groups.indices.filter { index in
      picked[index] == nil && groups[index].tracks.contains(where: changes)
        && !picked[(index + 1)...].contains { $0.map(changes) ?? false }
    }.map { groups[$0].name }
  }

  /// 목록 요약에서 본 장소를 덮어쓰는 항목이 있는 묶음의 이름
  static func groupsChangingPlace(_ activity: ActivitySummary) -> [String] {
    activity.trackGroups.filter { group in group.tracks.contains { $0.place != nil } }.map(\.name)
  }

  // MARK: 일정 카드

  /// 일정 카드의 줄: 남은 묶음이 있는 기본 일정 자리는 안내 한 줄, 나머지는 해석된 일정(대신한 일정은 그 자리에, 더하는 일정은 끝에)
  enum ScheduleRow {
    case pending(ActivitySchedule, groups: [String])
    case shown(ActivitySchedule)

    var schedule: ActivitySchedule {
      switch self {
      case .pending(let schedule, _), .shown(let schedule): schedule
      }
    }
  }

  static func scheduleRows(_ activity: Activity, chosen: Set<String>) -> [ScheduleRow] {
    let overrides = activity.chosenTracks(chosen).map(\.overrides)
    let base = activity.schedules.flatMap { schedule -> [ScheduleRow] in
      let pending = groupsReplacing(activity, scheduleID: schedule.id, chosen: chosen)
      if !pending.isEmpty { return [.pending(schedule, groups: pending)] }
      let replacing = overrides.last { !$0.replacing(schedule.id).isEmpty }?.replacing(schedule.id)
      return (replacing ?? [schedule]).map(ScheduleRow.shown)
    }
    let added = overrides.flatMap { $0.schedules.filter { $0.replacesScheduleId == nil } }
    return base + added.map(ScheduleRow.shown)
  }

  // MARK: 구분 줄

  /// 머리의 구분 줄(시안 ③ ③-e ③-g): 고르기 전 `캠퍼스·트랙을 선택해주세요`, 일부 `서울 · 트랙을 선택해주세요`, 다 고르면 `서울 · 피지컬 AI`
  static func trackLine(_ groups: [ActivityTrackGroup<ActivityTrackSummary>], chosen: Set<String>)
    -> String
  {
    let picked = groups.compactMap { group in group.tracks.first { chosen.contains($0.id) }?.name }
    let rest = groups.filter { group in !group.tracks.contains { chosen.contains($0.id) } }
      .map(\.name).joined(separator: "·")
    guard !rest.isEmpty else { return picked.joined(separator: " · ") }
    return (picked + ["\(rest)\(objectParticle(rest)) 선택해주세요"]).joined(separator: " · ")
  }

  /// `캠퍼스·트랙을 선택하면 볼 수 있어요`(시안 ③-f). `what`은 `볼 수 있는 일정이에요` 같은 뒷말
  static func chooseText(_ groupNames: [String], what: String = "볼 수 있어요") -> String {
    let joined = groupNames.joined(separator: "·")
    return "\(joined)\(objectParticle(joined)) 선택하면 \(what)"
  }

  // MARK: 바뀐 칸 토스트

  /// 항목을 고른 뒤 보이는 값이 있고 그 값이 전과 다른 칸을 알리는 글(시안 ③-i, Android와 같은 판정). 안내와 빈 값은 보이는 값이 아니다.
  /// 칸은 서버 칸 순서(장소 → 자격 → 참여비 → 혜택 → 활동 기간 → 일정)다.
  /// `장소가 …`, `장소와 일정이 …`, 셋 이상은 `장소 외 2개 정보가 …` + `서울 캠퍼스 기준으로 바뀌었어요`. 바뀐 칸이 없으면 nil
  static func changeMessage(
    _ activity: Activity, from before: Set<String>, to after: Set<String>, basis: String
  ) -> String? {
    let old = shownFields(activity, before)
    let changed = shownFields(activity, after).enumerated().filter { index, field in
      field.value != nil && field.value != old[index].value
    }.map(\.element.label)
    var labels: [String] = []
    for label in changed where !labels.contains(label) { labels.append(label) }
    let subject: String
    switch labels.count {
    case 0: return nil
    case 1: subject = labels[0] + particle(labels[0], "이", "가")
    case 2:
      subject =
        labels[0] + particle(labels[0], "과", "와") + " " + labels[1] + particle(labels[1], "이", "가")
    default: subject = "\(labels[0]) 외 \(labels.count - 1)개 정보가"
    }
    return "\(subject) \(basis) 기준으로 바뀌었어요"
  }

  /// 칸마다 화면에 보이는 값. 안내로 보이거나 값이 비어 그리지 않는 칸은 nil
  private static func shownFields(_ activity: Activity, _ chosen: Set<String>)
    -> [(label: String, value: AnyHashable?)]
  {
    let resolved = activity.resolved(chosen)
    func shown(_ field: Field, _ value: AnyHashable?) -> AnyHashable? {
      groupsChanging(activity, field, chosen: chosen).isEmpty ? value : nil
    }
    func nonEmpty<Value: Collection & Hashable>(_ value: Value) -> Value? {
      value.isEmpty ? nil : value
    }
    let schedules = scheduleRows(activity, chosen: chosen).compactMap { row in
      if case .shown(let schedule) = row { schedule } else { nil }
    }
    return [
      ("장소", shown(.place, resolved.place)),
      ("자격", shown(.eligibility, nonEmpty(resolved.eligibility))),
      ("자격", shown(.preferredEligibility, nonEmpty(resolved.preferredEligibility))),
      ("참여비", shown(.fee, resolved.fee.flatMap(nonEmpty))),
      ("혜택", shown(.benefits, nonEmpty(resolved.benefits))),
      ("활동 기간", shown(.period, resolved.period == .empty ? nil : resolved.period)),
      ("일정", nonEmpty(schedules)),
    ]
  }

  // MARK: 조사

  /// 받침이 있으면 `을`, 없으면 `를`(한글이 아닌 끝 글자는 `을(를)`)
  private static func objectParticle(_ word: String) -> String {
    particle(word, "을", "를")
  }

  /// 끝 글자에 받침이 있으면 `consonant`, 없으면 `vowel`. 한글이 아니면 `consonant(vowel)`
  private static func particle(_ word: String, _ consonant: String, _ vowel: String) -> String {
    guard let last = word.unicodeScalars.last?.value, (0xAC00...0xD7A3).contains(last) else {
      return "\(consonant)(\(vowel))"
    }
    return (last - 0xAC00) % 28 == 0 ? vowel : consonant
  }
}
