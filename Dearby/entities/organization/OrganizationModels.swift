import Foundation

// 조직 응답 모델(서버 organization.md). 프로그램이 조직을 한 방향으로 참조하므로 이 파일은 프로그램을 모른다

/// 조직. 조직 조회 응답과 프로그램 응답의 `organization`이 같은 모양이다(`logoInherited`는 앱이 쓰지 않아 읽지 않는다).
/// `logoUrl`은 "보여 줄 로고"다(없으면 상위 조직의 것이 이어진다, 서버 organization.md "로고 이어 쓰기")
nonisolated struct Organization: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let logoUrl: String?
  let brandColor: String?
  /// 로고가 없을 때 썸네일에 쓰는 한 글자
  let initial: String?
  /// 상위 조직 사슬(최상위가 맨 앞). 최상위 조직이면 빈 목록
  let ancestors: [OrganizationSummary]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    logoUrl = try container.decodeIfPresent(String.self, forKey: .logoUrl)
    brandColor = try container.decodeIfPresent(String.self, forKey: .brandColor)
    initial = try container.decodeIfPresent(String.self, forKey: .initial)
    ancestors = try container.decodeIfPresent([OrganizationSummary].self, forKey: .ancestors) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, logoUrl, brandColor, initial, ancestors
  }

  var summary: OrganizationSummary {
    OrganizationSummary(
      id: id, name: name, logoUrl: logoUrl, brandColor: brandColor, initial: initial)
  }

  /// 조직 줄 메뉴의 순서: 이 조직부터 위로. 시안의 "최대 5단계"는 서버가 자르지 않는 앱 규칙이라 여기서 자른다
  var menuChain: [OrganizationSummary] {
    Array(([summary] + ancestors.reversed()).prefix(Self.maxMenuLevels))
  }

  static let maxMenuLevels = 5
}

/// 조직 요약(서버 organization.md "요약"): 다섯 칸에 목록 · 검색에서 위치를 그리는 `ancestorNames`와 `region`을 더한 것.
/// 조직 응답의 `ancestors` 안에는 `ancestorNames` · `region`이 없을 수 있어 빈 값으로 읽는다
nonisolated struct OrganizationSummary: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let logoUrl: String?
  let brandColor: String?
  let initial: String?
  /// 최상위부터 바로 위 상위 조직까지의 이름(최상위면 빈 목록). 같은 이름의 학과가 여러 학교에 있어 이름만으로 못 고를 때 앞에 붙여 그린다
  let ancestorNames: [String]
  /// 지역("서울 중랑구"). 상위가 없는 같은 이름 학교를 가른다. 못 읽은 주소면 `nil`
  let region: String?

  init(
    id: String, name: String, logoUrl: String?, brandColor: String?, initial: String?,
    ancestorNames: [String] = [], region: String? = nil
  ) {
    self.id = id
    self.name = name
    self.logoUrl = logoUrl
    self.brandColor = brandColor
    self.initial = initial
    self.ancestorNames = ancestorNames
    self.region = region
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    logoUrl = try container.decodeIfPresent(String.self, forKey: .logoUrl)
    brandColor = try container.decodeIfPresent(String.self, forKey: .brandColor)
    initial = try container.decodeIfPresent(String.self, forKey: .initial)
    ancestorNames = try container.decodeIfPresent([String].self, forKey: .ancestorNames) ?? []
    region = try container.decodeIfPresent(String.self, forKey: .region)
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, logoUrl, brandColor, initial, ancestorNames, region
  }

  /// 이름 아래 보조 줄: 상위 조직이 있으면 "서울대학교 › 공과대학", 없으면 지역
  var subtitle: String? {
    ancestorNames.isEmpty ? region : ancestorNames.joined(separator: " › ")
  }
}

/// `GET /v1/organizations/{id}/children`의 한 쪽
nonisolated struct OrganizationPage: Decodable, Sendable {
  let items: [OrganizationSummary]
  let totalCount: Int
}
