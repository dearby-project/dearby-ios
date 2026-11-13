import Foundation
import Observation

/// 분류 나무 하나(직무 또는 직급)를 한 번에 받는다. 운영자가 관리하는 짧은 목록이라 쪽 나누기가 없고, 고르기 화면마다 하나씩 만들어 쓴다.
/// 보이던 나무는 다시 받기가 실패해도 둔다
@Observable
final class ClassificationTreeStore {
  enum Kind {
    case job
    case rank

    var path: String {
      switch self {
      case .job: "/v1/job-categories"
      case .rank: "/v1/rank-categories"
      }
    }

    /// 불러오지 못했을 때 문구의 대상
    var subject: String {
      switch self {
      case .job: "직무 목록"
      case .rank: "직급 목록"
      }
    }
  }

  enum Status {
    case loading
    case loaded
    case failed(String)
  }

  let kind: Kind
  private(set) var status: Status = .loading
  private(set) var roots: [ClassificationNode] = []
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var hasLoaded = false

  init(kind: Kind) {
    self.kind = kind
  }

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    if !hasLoaded { status = .loading }
    let request = APIRequest(method: .get, path: kind.path)
    let result: Result<ClassificationTree, any Error> = await Task {
      do {
        return .success(try await session.sendPublic(request, as: ClassificationTree.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation else { return }
    switch result {
    case .success(let tree):
      roots = tree.items
      hasLoaded = true
      status = .loaded
    case .failure(let error):
      if !hasLoaded { status = .failed(LoadFailure.message(for: error, subject: kind.subject)) }
    }
  }
}
