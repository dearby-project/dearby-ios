import Foundation

/// 구분(캠퍼스 · 트랙)의 "표시 규칙"(서버 activity.md "표시 규칙(고르기 전·일부만 고름)"): 고르기 전에는 항목이 덮어쓰는 칸의 값을
/// 나열하지 않고 어떤 묶음을 골라야 볼 수 있는지 안내한다. 이 앱은 아직 고르는 화면이 없어(#19) 모든 묶음이 "고르지 않음"이고,
/// 그래서 남은 묶음은 그 칸을 덮어쓰는 항목이 하나라도 있는 묶음 전부다. 덮어쓰기가 없는 칸은 기본값 그대로다.
/// 웹 `entities/activity/lib/choices.ts`와 같은 판정과 문구다
nonisolated enum ActivityChoices {
  /// 항목이 덮어쓸 수 있는 칸(일정 제외)
  enum Field: Sendable {
    case place, eligibility, fee, benefits, period
  }

  /// 그 칸을 덮어쓰는 항목이 있는 묶음의 이름(묶음 순서)
  static func groupsChanging(_ activity: Activity, _ field: Field) -> [String] {
    activity.trackGroups.filter { group in
      group.tracks.contains { track in
        let overrides = track.overrides
        return switch field {
        case .place: overrides.place != nil
        case .eligibility: overrides.eligibility != nil
        case .fee: overrides.fee != nil
        case .benefits: overrides.benefits != nil
        case .period: overrides.period != nil
        }
      }
    }.map(\.name)
  }

  /// 그 기본 일정을 대신하는 일정을 가진 항목이 있는 묶음의 이름
  static func groupsReplacing(_ activity: Activity, scheduleID: String) -> [String] {
    activity.trackGroups.filter { group in
      group.tracks.contains { track in
        track.overrides.schedules.contains { $0.replacesScheduleId == scheduleID }
      }
    }.map(\.name)
  }

  /// 기본 일정에 더하는 일정을 가진 항목이 있는 묶음의 이름
  static func groupsAdding(_ activity: Activity) -> [String] {
    activity.trackGroups.filter { group in
      group.tracks.contains { track in
        track.overrides.schedules.contains { $0.replacesScheduleId == nil }
      }
    }.map(\.name)
  }

  /// 목록 요약에서 본 장소를 덮어쓰는 항목이 있는 묶음의 이름
  static func groupsChangingPlace(_ activity: ActivitySummary) -> [String] {
    activity.trackGroups.filter { group in group.tracks.contains { $0.place != nil } }.map(\.name)
  }

  /// `캠퍼스·트랙을 선택하면 볼 수 있어요`(시안 ③-f). `what`은 `볼 수 있는 일정이에요` 같은 뒷말
  static func chooseText(_ groupNames: [String], what: String = "볼 수 있어요") -> String {
    let joined = groupNames.joined(separator: "·")
    return "\(joined)\(objectParticle(joined)) 선택하면 \(what)"
  }

  /// 받침이 있으면 `을`, 없으면 `를`(한글이 아닌 끝 글자는 `을(를)`)
  private static func objectParticle(_ word: String) -> String {
    guard let last = word.unicodeScalars.last?.value, (0xAC00...0xD7A3).contains(last) else {
      return "을(를)"
    }
    return (last - 0xAC00) % 28 == 0 ? "를" : "을"
  }
}
