import Foundation
import Observation

/// 조직의 하위 조직(`GET /v1/organizations/{id}/children`). 한 번에 100개(서버 최대)를 받고 쪽을 더 넘기지 않는다:
/// 바로 아래 하위 조직이 101곳을 넘는 일은 보지 못해 이어 받기를 만들지 않았다(넘으면 앞 100곳만 보인다).
/// 보이던 목록은 다시 받기가 실패해도 둔다
@Observable
final class OrganizationChildrenStore {
  enum Status {
    case loading
    case loaded
    case failed(String)
  }

  private(set) var status: Status = .loading
  private(set) var items: [OrganizationSummary] = []
  @ObservationIgnored private let id: String
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var hasLoaded = false

  init(id: String) {
    self.id = id
  }

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    if !hasLoaded { status = .loading }
    #if DEBUG
      if DebugFixtures.isOn {
        items = []
        status = .loaded
        return
      }
    #endif
    let request = APIRequest(
      method: .get, path: "/v1/organizations/\(id)/children",
      query: [URLQueryItem(name: "size", value: "100")])
    let result: Result<OrganizationPage, any Error> = await Task {
      do {
        return .success(try await session.sendPublic(request, as: OrganizationPage.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation else { return }
    switch result {
    case .success(let page):
      items = page.items
      hasLoaded = true
      status = .loaded
    case .failure(let error):
      if !hasLoaded { status = .failed(LoadFailure.message(for: error, subject: "하위 조직")) }
    }
  }
}
