import Foundation

/// 고른 구분 항목으로 정한 활동의 값(서버 activity.md "해석 규칙", 서버 `Activity.resolve`와 같은 규칙).
/// 고르지 않으면 활동의 값 그대로다. 고르기 전 · 일부만 골랐을 때 값 대신 안내를 보이는 것은 `ActivityChoices`(표시 규칙)다
nonisolated struct ResolvedActivity: Hashable, Sendable {
  let place: ActivityPlace?
  let eligibility: [String]
  let preferredEligibility: [String]
  let fee: String?
  let benefits: [String]
  let period: ActivityRange
  /// 기본 일정 순서로 대신한 일정을 그 자리에 넣고, 고른 항목의 더하는 일정을 묶음 순서대로 뒤에 붙인 것
  let schedules: [ActivitySchedule]
}

extension Activity {
  /// 묶음 순서로 늘어놓은 고른 항목. 모르는 id는 고르지 않은 것이고, 한 묶음에서 둘 이상이면 항목 순서로 처음 것만 본다
  nonisolated func chosenTracks(_ trackIDs: Set<String>) -> [ActivityTrack] {
    trackGroups.compactMap { group in group.tracks.first { trackIDs.contains($0.id) } }
  }

  /// 칸마다 그 칸을 덮어쓴 마지막 항목의 값(없으면 활동의 값)을 통째로 쓴다(같은 칸은 뒤 묶음이 이긴다).
  /// 기본 일정마다 그것을 대신하는 일정을 가진 마지막 항목의 일정들(없으면 기본 일정)을 내고, 진 항목의 대신하기는 버린다
  nonisolated func resolved(_ trackIDs: Set<String>) -> ResolvedActivity {
    let overrides = chosenTracks(trackIDs).map(\.overrides)
    let replaced = schedules.flatMap { base in
      overrides.last { !$0.replacing(base.id).isEmpty }?.replacing(base.id) ?? [base]
    }
    let added = overrides.flatMap { $0.schedules.filter { $0.replacesScheduleId == nil } }
    return ResolvedActivity(
      place: overrides.compactMap(\.place).last ?? place,
      eligibility: overrides.compactMap(\.eligibility).last ?? eligibility,
      preferredEligibility: overrides.compactMap(\.preferredEligibility).last
        ?? preferredEligibility,
      fee: overrides.compactMap(\.fee).last ?? fee,
      benefits: overrides.compactMap(\.benefits).last ?? benefits,
      period: overrides.compactMap(\.period).last ?? period,
      schedules: replaced + added)
  }
}

extension ActivityTrackOverrides {
  /// 그 기본 일정을 대신하는 일정(항목 안의 순서)
  nonisolated func replacing(_ scheduleID: String) -> [ActivitySchedule] {
    schedules.filter { $0.replacesScheduleId == scheduleID }
  }

  /// 기본 일정에 더하는 일정이 있다
  nonisolated var adds: Bool { schedules.contains { $0.replacesScheduleId == nil } }
}
