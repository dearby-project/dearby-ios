import Foundation
import Observation

/// 홈의 "내 활동" 묶음이 쓰는 내 활동 목록(`GET /v1/my-activities?sort=STATUS`, 로그인 필요, 서버 participation.md).
/// 첫 쪽만 받는다. 행은 응답의 `activity`(공개 목록 항목과 같은 모양)만 읽는다.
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

  /// 홈 묶음은 짧게 보인다(시안 ① 3~5행). 전체는 참여 이력 화면이 맡는다
  private static let pageSize = 5

  private(set) var status: Status = .idle
  private(set) var items: [ActivitySummary] = []
  private(set) var failureMessage: String?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var loadedFor: String?

  /// 다시 받는다. 실패했으면 false. 받는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다(true)
  /// 보이던 목록은 실패해도 그대로 둔다
  @discardableResult
  func load(using session: SessionStore) async -> Bool {
    guard let userID = session.userID else {
      reset()
      return true
    }
    // 로그아웃 없이 다른 계정이 되면 이전 계정의 목록을 먼저 비운다
    if loadedFor != userID { reset() }
    generation += 1
    let started = generation
    // 받은 적 있는 목록(빈 목록 포함)은 다시 받는 동안 그대로 둔다: 홈이 다시 보일 때마다 불러서 자리 표시가 깜빡이지 않게
    if status != .loaded { status = .loading }
    let request = APIRequest(
      method: .get, path: "/v1/my-activities",
      query: [
        // 끝난 활동과 찜은 홈 묶음에 넣지 않는다(찜 포함 여부는 서버 문서 "정할 것"에 열려 있다)
        URLQueryItem(name: "status", value: "PARTICIPATING,WAITING,SELECTING"),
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
      loadedFor = userID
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
    loadedFor = nil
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
