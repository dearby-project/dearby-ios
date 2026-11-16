import Foundation

/// 관련 활동이 가리키는 것(서버 activity.md "관련 활동", 계약 02 "관련 활동"): 활동(회차) 하나 또는 시리즈(서버의 프로그램) 전체
nonisolated enum RelatedActivityKind: String, Decodable, Hashable, Sendable {
  case activity = "ACTIVITY"
  case series = "SERIES"
  case unknown

  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = Self(rawValue: text) ?? .unknown
  }
}

/// 활동 한 건 응답의 `related`: 이 활동이 고른 관련 활동
nonisolated struct RelatedActivity: Decodable, Hashable, Sendable {
  let kind: RelatedActivityKind
  /// 시리즈. 활동을 가리키면 그 활동의 프로그램
  let series: Program?
  /// 활동을 가리키면 그 활동, 시리즈를 가리키면 지금 회차(모집 중 → 모집 예정 → 지난 회차). 회차가 없으면 nil
  let activity: ActivitySummary?
  /// 같은 호스트인지. false면 이 활동이 "회원이 연 활동"이고 그쪽 호스트가 운영하지 않는다고 적는다
  let sameHost: Bool

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    kind = try container.decode(RelatedActivityKind.self, forKey: .kind)
    series = try container.decodeIfPresent(Program.self, forKey: .series)
    activity = try container.decodeIfPresent(ActivitySummary.self, forKey: .activity)
    sameHost = try container.decodeIfPresent(Bool.self, forKey: .sameHost) ?? true
  }

  private enum CodingKeys: String, CodingKey {
    case kind, series, activity, sameHost
  }
}

/// 이 활동(또는 시리즈)을 관련 활동으로 고른 활동 하나(`GET /v1/activities/{id}/related-activities`,
/// `GET /v1/programs/{id}/related-activities`의 `items`)
nonisolated struct RelatingActivity: Decodable, Hashable, Identifiable, Sendable {
  let activity: ActivitySummary
  let kind: RelatedActivityKind
  /// 같은 호스트가 연 활동이면 표시 없이 그 활동의 일부로 보인다. 아니면 `회원이 연 활동`
  let sameHost: Bool

  var id: String { activity.id }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activity = try container.decode(ActivitySummary.self, forKey: .activity)
    kind = try container.decodeIfPresent(RelatedActivityKind.self, forKey: .kind) ?? .activity
    sameHost = try container.decodeIfPresent(Bool.self, forKey: .sameHost) ?? true
  }

  private enum CodingKeys: String, CodingKey {
    case activity, kind, sameHost
  }
}

nonisolated struct RelatingActivityList: Decodable, Sendable {
  let items: [RelatingActivity]
}
