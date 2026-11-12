import Foundation
import Observation

/// 홈의 "내 활동" 묶음이 쓰는 내 활동 목록(`GET /v1/my-activities?sort=STATUS`, 로그인 필요, 서버 participation.md).
/// 담은 활동은 수십 건으로 보고 쪽 없이 한 번에 받는다. 행은 응답의 `activity`(공개 목록 항목과 같은 모양)만 읽는다.
/// 로그인 상태가 바뀌면 부르는 쪽이 `load`나 `reset`을 부른다
@Observable
final class MyActivitiesStore {
  enum Status: Equatable {
    /// 아직 묻지 않았다(로그아웃 상태 포함)
    case idle
    /// 처음 받는 중(보이는 목록이 없다)
    case loading
    case loaded
    case failed
  }

  private static let pageSize = 100

  private(set) var status: Status = .idle
  private(set) var items: [ActivitySummary] = []
  private(set) var failureMessage: String?
  @ObservationIgnored private var generation = 0

  /// 다시 받는다. 실패했으면 false. 받는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다(true)
  /// 보이던 목록은 실패해도 그대로 둔다
  @discardableResult
  func load(using session: SessionStore) async -> Bool {
    guard let userID = session.userID else {
      reset()
      return true
    }
    generation += 1
    let started = generation
    if items.isEmpty { status = .loading }
    let request = APIRequest(
      method: .get, path: "/v1/my-activities",
      query: [
        URLQueryItem(name: "sort", value: "STATUS"),
        URLQueryItem(name: "size", value: String(Self.pageSize)),
      ])
    // 기다리는 화면이 취소돼도 요청은 끝까지 간다
    let result: Result<MyActivityPage, any Error> = await Task {
      do {
        return .success(try await session.send(request, as: MyActivityPage.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation, session.userID == userID else { return true }
    switch result {
    case .success(let page):
      items = page.items.map(\.activity)
      status = .loaded
      failureMessage = nil
      return true
    case .failure(let error):
      if items.isEmpty {
        status = .failed
        failureMessage = LoadFailure.message(for: error, subject: "내 활동")
      }
      return false
    }
  }

  /// 로그아웃: 목록을 비우고 받던 답은 버린다
  func reset() {
    generation += 1
    status = .idle
    items = []
    failureMessage = nil
  }
}

/// `GET /v1/my-activities`의 한 쪽. 행을 그리는 데는 `activity`만 쓴다
nonisolated private struct MyActivityPage: Decodable, Sendable {
  let items: [Entry]

  struct Entry: Decodable, Sendable {
    let activity: ActivitySummary
  }
}
