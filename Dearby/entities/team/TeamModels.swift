import Foundation

// 팀(서버 team.md, 계약 02 "## 팀"). 연락처를 나눈 회원끼리 지원 전에 팀을 꾸려 팀으로 지원하고,
// 활동 안 팀 꾸리기 기간에는 확정된 참가자끼리 팀을 맺는다. 호스트 화면(팀 나누기 · 팀 승인)은 앱에 없다

/// 지원 방식: 개인(기본) · 팀으로만 · 개인 또는 팀. 모르는 값은 개인으로 읽는다
nonisolated enum TeamApplyMode: String, Hashable, Sendable {
  case individual = "INDIVIDUAL"
  case team = "TEAM"
  case either = "EITHER"

  /// 지원 전에 팀을 받는다
  var acceptsTeams: Bool { self != .individual }
}

extension TeamApplyMode: Decodable {
  nonisolated init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = TeamApplyMode(rawValue: text) ?? .individual
  }
}

/// 활동의 팀 설정(`GET /v1/activities/{id}/team-settings`, 토큰 없이)
nonisolated struct TeamSettings: Decodable, Hashable, Sendable {
  let applyMode: TeamApplyMode
  let minMembers: Int?
  let maxMembers: Int?
  /// 활동 안 팀 꾸리기를 켰다
  let inActivity: Bool
  /// 활동 안 팀 꾸리기 기간(비운 쪽을 채운 값)
  let formationPeriod: ActivityRange?
  /// 지금 활동 안 팀 꾸리기 기간이다
  let formationOpen: Bool

  /// 팀 화면이 쓸 것이 있다(팀을 받거나 활동 안에서 꾸린다)
  var usesTeams: Bool { applyMode.acceptsTeams || inActivity }

  /// `2~4명` · `2명부터` · `4명까지`. 둘 다 없으면 nil
  var sizeText: String? {
    switch (minMembers, maxMembers) {
    case (let min?, let max?) where min == max: "\(min)명"
    case (let min?, let max?): "\(min)~\(max)명"
    case (let min?, nil): "\(min)명부터"
    case (nil, let max?): "\(max)명까지"
    default: nil
    }
  }
}

/// 팀을 꾸린 쪽: 지원 전 · 활동 안 · 호스트
nonisolated enum TeamOrigin: String, Hashable, Sendable {
  case preApply = "PRE_APPLY"
  case inActivity = "IN_ACTIVITY"
  case host = "HOST"
  case unknown = "UNKNOWN"
}

extension TeamOrigin: Decodable {
  nonisolated init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = TeamOrigin(rawValue: text) ?? .unknown
  }
}

/// 팀의 상태: 꾸리는 중 · 지원함 · 활동 중
nonisolated enum TeamStatus: String, Hashable, Sendable {
  case forming = "FORMING"
  case applied = "APPLIED"
  case active = "ACTIVE"
  case unknown = "UNKNOWN"

  var label: String {
    switch self {
    case .forming: "꾸리는 중"
    case .applied: "지원함"
    case .active: "활동 중"
    case .unknown: ""
    }
  }
}

extension TeamStatus: Decodable {
  nonisolated init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = TeamStatus(rawValue: text) ?? .unknown
  }
}

/// 팀원(서버 team.md "팀원의 연락처"). `contacts` · `receivedCardId`는 지원 전 팀을 그 팀원이 볼 때 나를 뺀 팀원에게만 실린다
nonisolated struct TeamMember: Decodable, Hashable, Identifiable, Sendable {
  let userId: String
  let handle: String?
  let name: String?
  let imageUrl: String?
  let leader: Bool
  /// 내게 보이는 연락처(공개로 켠 것과 내게 건넨 명함에 담은 것). 실리지 않으면 nil, 보이는 것이 없으면 빈 배열
  let contacts: [Contact]?
  /// 그 팀원이 내게 건넨 명함(`GET /v1/received-cards/{id}`). 건네지 않았거나 거뒀으면 nil
  let receivedCardId: String?

  /// 연락처를 싣는 줄이다(지원 전 팀의 다른 팀원)
  var sharesContacts: Bool { contacts != nil }

  var id: String { userId }
  var displayName: String { name ?? handle ?? "알 수 없는 사람" }
}

/// 초대 · 합류 요청에 실리는 사람
nonisolated struct TeamPerson: Decodable, Hashable, Sendable {
  let userId: String
  let handle: String?
  let name: String?
  let imageUrl: String?

  var displayName: String { name ?? handle ?? "알 수 없는 사람" }
}

/// 초대에 실리는 팀 요약
nonisolated struct TeamSummary: Decodable, Hashable, Sendable {
  let id: String
  let activityId: String
  let name: String
}

/// 초대(`INVITE`: 팀장이 회원을) · 합류 요청(`JOIN_REQUEST`: 팀이 없는 참가자가 팀에)
nonisolated struct TeamInvitation: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let kind: String
  let status: String
  let team: TeamSummary
  /// 팀원이 될 사람
  let user: TeamPerson
  let sender: TeamPerson
  let message: String?
  let reply: String?

  var isJoinRequest: Bool { kind == "JOIN_REQUEST" }
}

/// 팀 하나
nonisolated struct Team: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let activityId: String
  let name: String
  let intro: String?
  let origin: TeamOrigin
  let status: TeamStatus
  let leaderId: String?
  let members: [TeamMember]
  /// 기다리는 초대 · 합류 요청(팀원에게만 실린다)
  let invitations: [TeamInvitation]
  let minMembers: Int?
  let maxMembers: Int?
  /// 지금 팀원이 팀을 고칠 수 있다(모집 마감 전 · 활동 안 팀 꾸리기 기간)
  let editable: Bool
  /// 바깥에서 지원하는 활동(수집한 활동)의 팀이다. 앱으로 지원하지 않고 팀장이 팀의 기록을 남긴다(서버 team.md "수집한 활동의 팀")
  let selfRecorded: Bool

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    activityId = try container.decode(String.self, forKey: .activityId)
    name = try container.decode(String.self, forKey: .name)
    intro = try container.decodeIfPresent(String.self, forKey: .intro)
    origin = try container.decodeIfPresent(TeamOrigin.self, forKey: .origin) ?? .unknown
    status = try container.decodeIfPresent(TeamStatus.self, forKey: .status) ?? .unknown
    leaderId = try container.decodeIfPresent(String.self, forKey: .leaderId)
    members = try container.decodeIfPresent([TeamMember].self, forKey: .members) ?? []
    invitations =
      try container.decodeIfPresent([TeamInvitation].self, forKey: .invitations) ?? []
    minMembers = try container.decodeIfPresent(Int.self, forKey: .minMembers)
    maxMembers = try container.decodeIfPresent(Int.self, forKey: .maxMembers)
    editable = try container.decodeIfPresent(Bool.self, forKey: .editable) ?? false
    selfRecorded = try container.decodeIfPresent(Bool.self, forKey: .selfRecorded) ?? false
  }

  private enum CodingKeys: String, CodingKey {
    case id, activityId, name, intro, origin, status, leaderId, members, invitations
    case minMembers, maxMembers, editable, selfRecorded
  }

  var isFull: Bool { maxMembers.map { members.count >= $0 } ?? false }

  /// 지원할 수 있는 인원인가(최소 이상 최대 이하)
  var hasValidSize: Bool {
    (minMembers.map { members.count >= $0 } ?? true)
      && (maxMembers.map { members.count <= $0 } ?? true)
  }
}

/// 팀 기록 결과(`PUT /v1/teams/{id}/record` · `…/stage-records`): 팀장 자신의 내 활동과 남긴 사람 · 건너뛴 사람.
/// 건너뛴 팀원은 지원함으로 담지 않았거나 그 단계가 그 사람의 트랙에 없다
nonisolated struct TeamRecordResult: Decodable, Sendable {
  let myActivity: MyActivity
  let appliedUserIds: [String]
  let skippedUserIds: [String]
}

/// 팀 목록(`GET /v1/activities/{id}/teams`)
nonisolated struct TeamList: Decodable, Sendable {
  let items: [Team]
}

/// 내 초대함(`GET /v1/team-invitations/me`)
nonisolated struct TeamInvitationInbox: Decodable, Sendable {
  let received: [TeamInvitation]
  let sent: [TeamInvitation]
}

/// 팀 찾기 목록의 사람(`GET /v1/activities/{id}/team-candidates`)
nonisolated struct TeamCandidate: Decodable, Hashable, Identifiable, Sendable {
  let userId: String
  let handle: String?
  let name: String?
  let imageUrl: String?
  let bio: String?
  let teamId: String?
  let teamName: String?

  var id: String { userId }
  var displayName: String { name ?? handle ?? "알 수 없는 사람" }
}

nonisolated struct TeamCandidateList: Decodable, Sendable {
  let items: [TeamCandidate]
}

/// "초대 받지 않기"
nonisolated struct TeamOptOut: Decodable, Sendable {
  let optedOut: Bool
}

// MARK: 본문

nonisolated struct TeamBody: Encodable, Sendable {
  let name: String
  let intro: String?
}

nonisolated struct TeamInviteBody: Encodable, Sendable {
  var handle: String?
  var userId: String?
  var message: String?
}

nonisolated struct TeamAnswerBody: Encodable, Sendable {
  let status: String
  let reply: String?
}

nonisolated struct TeamMessageBody: Encodable, Sendable {
  let message: String?
}

nonisolated struct TeamLeaderBody: Encodable, Sendable {
  let userId: String
}

nonisolated struct TeamRecordBody: Encodable, Sendable {
  let trackIds: [String]?
}

nonisolated struct TeamStageRecordBody: Encodable, Sendable {
  let scheduleId: String
  let statusOptionId: String
}
