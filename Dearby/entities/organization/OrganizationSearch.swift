import Foundation

// 조직 이름 검색(서버 organization.md "GET /v1/organizations"의 `q`). 확인된 조직만 오고 이름 순이며,
// 이름이 검색어로 시작하는 조직이 앞이다. 같은 이름의 학과가 여러 학교에 있어 `ancestorNames`로 위치를 함께 보인다

/// 조직 검색 결과 한 줄. `ancestorNames`는 최상위부터 바로 위 상위 조직까지의 이름이다(최상위면 빈 목록)
nonisolated struct OrganizationSearchItem: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let logoUrl: String?
  let brandColor: String?
  let initial: String?
  let ancestorNames: [String]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    logoUrl = try container.decodeIfPresent(String.self, forKey: .logoUrl)
    brandColor = try container.decodeIfPresent(String.self, forKey: .brandColor)
    initial = try container.decodeIfPresent(String.self, forKey: .initial)
    ancestorNames = try container.decodeIfPresent([String].self, forKey: .ancestorNames) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, logoUrl, brandColor, initial, ancestorNames
  }

  var summary: OrganizationSummary {
    OrganizationSummary(
      id: id, name: name, logoUrl: logoUrl, brandColor: brandColor, initial: initial)
  }
}

/// `GET /v1/organizations?q=`의 한 쪽
nonisolated struct OrganizationSearchPage: Decodable, Sendable {
  let items: [OrganizationSearchItem]
  let totalCount: Int
}

nonisolated enum OrganizationSearch {
  /// 서버가 받는 검색어 길이(100자를 넘으면 400)
  static let maxQueryLength = 100
  /// 한 번에 받는 수. 더 찾으려면 검색어를 이어 쓴다
  static let pageSize = 20

  /// 앞뒤 공백을 지운 검색어로 한 쪽을 묻는 요청. 비면 `nil`(서버도 비면 검색하지 않는다)
  static func request(_ query: String) -> APIRequest? {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return nil }
    return APIRequest(
      method: .get, path: "/v1/organizations",
      query: [
        URLQueryItem(name: "q", value: query.clamped(toScalars: maxQueryLength)),
        URLQueryItem(name: "size", value: String(pageSize)),
      ])
  }
}
