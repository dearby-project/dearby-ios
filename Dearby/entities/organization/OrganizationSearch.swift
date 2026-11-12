import Foundation

// 조직 이름 검색(서버 organization.md "GET /v1/organizations"의 `q`). 확인된 조직만 오고 이름 순이며,
// 이름이 검색어로 시작하는 조직이 앞이다. 한 줄은 `OrganizationSummary`다(`ancestorNames` · `region`으로 같은 이름을 가른다)

/// `GET /v1/organizations?q=`의 한 쪽
nonisolated struct OrganizationSearchPage: Decodable, Sendable {
  let items: [OrganizationSummary]
  let totalCount: Int
}

nonisolated enum OrganizationSearch {
  /// 서버가 받는 검색어 길이(100자를 넘으면 400)
  static let maxQueryLength = 100
  /// 한 번에 받는 수. 꽉 찬 쪽 뒤에만 다음 쪽을 받는다
  static let pageSize = 20

  /// 앞뒤 공백을 지운 검색어로 `page`(0부터) 한 쪽을 묻는 요청. 비면 `nil`(서버도 비면 검색하지 않는다)
  static func request(_ query: String, page: Int = 0) -> APIRequest? {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return nil }
    return APIRequest(
      method: .get, path: "/v1/organizations",
      query: [
        URLQueryItem(name: "q", value: query.clamped(toScalars: maxQueryLength)),
        URLQueryItem(name: "page", value: String(page)),
        URLQueryItem(name: "size", value: String(pageSize)),
      ])
  }
}
