import Foundation
import Observation

// 조직에서 쓸 직급(서버 rank-category.md "조직에서 쓸 직급", `GET /v1/organizations/{id}/rank-categories`).
// 직급 고르기가 고른 조직의 직급 조각을 먼저 보이고, 없거나 사용자가 원하면 전체 나무로 넘어가는 데 쓴다

/// 쓸 직급이 어디서 왔는지
nonisolated enum OrganizationRankSource: String, Decodable, Sendable {
  /// 이 조직에 붙임
  case selfAttached = "SELF"
  /// 상위 조직에 붙임
  case ancestor = "ANCESTOR"
  /// 조직 종류의 기본값
  case `default` = "DEFAULT"
}

/// 직급을 붙인 조직(`SELF` · `ANCESTOR`일 때)
nonisolated struct OrganizationRankSourceOrganization: Decodable, Hashable, Sendable {
  let id: String
  let name: String
}

/// 응답. `rankCategory`는 쓸 직급의 뿌리 노드와 그 아래 분류 모두이고 쓸 것이 없으면 `nil`이다(그때 `source`도 `nil`).
/// 노드는 직급 나무의 노드와 같은 모양이라 같은 코드로 그린다. `source`는 앱이 모르는 값이 와도 읽도록 문자열로 받는다
nonisolated struct OrganizationRankCategories: Decodable, Sendable {
  let source: String?
  let sourceOrganization: OrganizationRankSourceOrganization?
  let rankCategory: ClassificationNode?

  /// 묶음 제목(예: "삼성에서 쓰는 직급", "회사 직급"). 쓸 직급이 없거나 모르는 출처면 `nil`
  var sourceText: String? {
    guard let rankCategory, let source, let known = OrganizationRankSource(rawValue: source) else {
      return nil
    }
    switch known {
    case .selfAttached, .ancestor:
      return sourceOrganization.map { "\($0.name)에서 쓰는 직급" }
    case .default:
      return "\(rankCategory.name) 직급"
    }
  }

  /// 제목 아래 출처 줄("출처: 회사 직급 분류"). 조직이나 상위 조직에 붙인 직급일 때만 있고, 종류 기본값은 제목이 이미 출처다
  var sourceNote: String? {
    guard let rankCategory, let source, OrganizationRankSource(rawValue: source) != .default,
      sourceText != nil
    else { return nil }
    return "출처: \(rankCategory.name) 직급 분류"
  }
}

/// 고른 조직 하나의 쓸 직급. 고르기 화면마다 하나씩 만들어 쓴다. 조직을 이름으로 더하는 중이면(id 없음) 만들지 않고 전체 나무로 간다.
/// 불러오지 못하면(`failed`) 화면은 전체 나무로 넘어갈 수 있다
@Observable
final class OrganizationRankStore {
  enum Status {
    case loading
    case loaded(OrganizationRankCategories)
    case failed(String)
  }

  private(set) var status: Status = .loading
  @ObservationIgnored private let organizationID: String
  @ObservationIgnored private var generation = 0

  init(organizationID: String) {
    self.organizationID = organizationID
  }

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    if case .failed = status { status = .loading }
    let request = APIRequest(
      method: .get, path: "/v1/organizations/\(organizationID)/rank-categories")
    let result: Result<OrganizationRankCategories, any Error> = await Task {
      do {
        return .success(
          try await session.sendPublic(request, as: OrganizationRankCategories.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation else { return }
    switch result {
    case .success(let ranks):
      status = .loaded(ranks)
    case .failure(let error):
      status = .failed(LoadFailure.message(for: error, subject: "조직의 직급 목록"))
    }
  }
}
