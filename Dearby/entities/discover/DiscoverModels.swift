import Foundation

// 발견 API의 응답 모델(서버 discover.md). 발견 목록의 한 줄은 프로그램(계약의 시리즈) 하나이고 대표 회차가 실린다

/// 발견 목록의 한 줄(`GET /v1/discover/activities`의 항목): 공개 목록의 활동 요약에 `recruitmentAlert` 하나를 더한 모양이다.
/// `activity`가 대표 회차이고 시리즈 이름은 `activity.program.name`이다
nonisolated struct DiscoverLine: Decodable, Hashable, Identifiable, Sendable {
  let activity: ActivitySummary
  /// 내가 그 대표 회차에 "열리면 알림"을 걸었는지. 토큰 없이 불렀으면 nil
  var recruitmentAlert: Bool?
  /// 기준점에서 가장 가까운 위치까지의 거리(km, 소수 첫째 자리). 반경으로 걸렀을 때만 온다
  var distanceKm: Double?

  var id: String { activity.id }

  init(from decoder: any Decoder) throws {
    activity = try ActivitySummary(from: decoder)
    let container = try decoder.container(keyedBy: CodingKeys.self)
    recruitmentAlert = try container.decodeIfPresent(Bool.self, forKey: .recruitmentAlert)
    distanceKm = try container.decodeIfPresent(Double.self, forKey: .distanceKm)
  }

  private enum CodingKeys: String, CodingKey {
    case recruitmentAlert, distanceKm
  }
}

/// 발견 목록의 한 쪽. `nextCursor`는 뜻을 읽지 않고 그대로 돌려보낸다(마지막 쪽이면 nil)
nonisolated struct DiscoverPage: Decodable, Sendable {
  let items: [DiscoverLine]
  let nextCursor: String?
  let totalCount: Int

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    items = try container.decode([DiscoverLine].self, forKey: .items)
    nextCursor = try container.decodeIfPresent(String.self, forKey: .nextCursor)
    totalCount = try container.decodeIfPresent(Int.self, forKey: .totalCount) ?? items.count
  }

  private enum CodingKeys: String, CodingKey {
    case items, nextCursor, totalCount
  }
}

/// 분야(`GET /v1/fields?recruiting=true`의 항목): 그 분야로 거른 발견 목록이 비지 않는 태그(지난 시리즈만 있는 분야 포함).
/// 순서는 서버 순서 그대로다
nonisolated struct DiscoverField: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  /// 그 분야 목록의 줄 수(지난 시리즈 포함). 서버가 안 주면 nil
  let programCount: Int?
  /// 그 가운데 모집 중 · 예정인 시리즈 수. 없을 수 있다
  let recruitingProgramCount: Int?
}

nonisolated struct DiscoverFieldList: Decodable, Sendable {
  let items: [DiscoverField]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    // 줄이 하나도 없다고 온(`programCount` 0) 분야는 칩으로 내지 않는다
    items = try container.decode([DiscoverField].self, forKey: .items).filter {
      ($0.programCount ?? 1) > 0
    }
  }

  private enum CodingKeys: String, CodingKey {
    case items
  }
}

/// 발견의 조직 한 줄(`GET /v1/discover/organizations`의 항목): 조직 요약에 `activityCount`(화면의 "활동 n개")를 더했다
nonisolated struct DiscoverOrganization: Decodable, Hashable, Identifiable, Sendable {
  let summary: OrganizationSummary
  /// 모집 중이거나 모집 예정인 공개 활동 수
  let activityCount: Int

  var id: String { summary.id }

  init(from decoder: any Decoder) throws {
    summary = try OrganizationSummary(from: decoder)
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activityCount = try container.decodeIfPresent(Int.self, forKey: .activityCount) ?? 0
  }

  private enum CodingKeys: String, CodingKey {
    case activityCount
  }
}

nonisolated struct DiscoverOrganizationList: Decodable, Sendable {
  let items: [DiscoverOrganization]
}

/// 이름 검색의 프로그램 쪽(`GET /v1/programs?q=`). 목록 화면용 응답의 다른 칸은 읽지 않는다
nonisolated struct ProgramSearchPage: Decodable, Sendable {
  let items: [Program]
}

/// "열리면 알림"의 상태(`GET` · `PUT /v1/recruitment-alerts/{activityId}`)
nonisolated struct RecruitmentAlertState: Decodable, Sendable {
  let alerted: Bool
}
