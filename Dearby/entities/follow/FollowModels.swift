import Foundation

// 조직 · 시리즈 팔로우(서버 follow.md). 계약의 "시리즈"는 서버의 프로그램이다

/// `PUT /v1/organization-follows/{id}` · `PUT /v1/program-follows/{id}`의 응답. 팔로워 수는 이 응답으로 바꾼다
nonisolated struct FollowState: Decodable, Sendable {
  let followerCount: Int
  let following: Bool
}

/// `GET /v1/follows/me`: 팔로우한 최근 순, 쪽 없이 전부
nonisolated struct MyFollows: Decodable, Sendable {
  let organizations: [FollowedOrganization]
  let programs: [FollowedProgram]
}

nonisolated struct FollowedOrganization: Decodable, Identifiable, Hashable, Sendable {
  let organization: OrganizationSummary
  let followedAt: Date

  var id: String { organization.id }
}

nonisolated struct FollowedProgram: Decodable, Identifiable, Hashable, Sendable {
  let program: Program
  let followedAt: Date

  var id: String { program.id }
}

/// 팔로우할 수 있는 곳 하나
nonisolated enum FollowTarget: Hashable, Sendable {
  case organization(String)
  case program(String)

  /// 팔로우 · 취소 주소
  var path: String {
    switch self {
    case .organization(let id): "/v1/organization-follows/\(id)"
    case .program(let id): "/v1/program-follows/\(id)"
    }
  }

  /// 문구에 쓰는 이름. 프로그램은 화면에서 시리즈라고 부른다
  var noun: String {
    switch self {
    case .organization: "조직"
    case .program: "시리즈"
    }
  }
}

nonisolated enum FollowLabels {
  /// `팔로워 1,234명`
  static func followerCount(_ count: Int) -> String {
    "팔로워 \(count.formatted())명"
  }

  /// 팔로우하거나 취소하지 못했을 때의 문구
  static func failureMessage(for error: Error, target: FollowTarget, cancelling: Bool) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.status == 404 && !cancelling:
      "찾을 수 없는 \(target.noun)이에요"
    default:
      cancelling
        ? "팔로우를 취소하지 못했어요. 잠시 뒤 다시 시도해 주세요"
        : "팔로우하지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }
}
