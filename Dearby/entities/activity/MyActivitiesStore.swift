import Foundation
import Observation

/// 내 활동 목록(`GET /v1/my-activities`, 로그인 필요, 서버 participation.md). 응답의 칸(상태 · 다음 일정 · 해석된 값)은
/// `MyActivity`가 모두 읽고, 행은 그것으로 그린다. 요청은 `Query`가 정한다: 홈 묶음(상태 순, 첫 쪽만)과
/// 참여 이력(날짜 순, 모든 쪽). 로그인 상태가 바뀌면 부르는 쪽이 `load`나 `reset`을 부른다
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

  /// 어떤 목록을 받는가
  struct Query: Sendable {
    /// 쉼표로 이은 `status`. nil이면 모두(찜 · 끝난 활동 포함)
    let statuses: String?
    /// `DATE` · `STATUS`
    let sort: String
    let pageSize: Int
    /// 끝까지 이어 받는다. 한 사용자가 담는 활동은 수십 건이라(서버 문서) 참여 이력은 한 번에 모두 받는다
    let loadsAllPages: Bool

    /// 홈 묶음은 짧게 보인다(시안 ① 3~5행). 끝난 활동과 찜은 넣지 않는다(찜 포함 여부는 서버 문서 "정할 것"에 열려 있다)
    static let home = Query(
      statuses: "PARTICIPATING,WAITING,SELECTING", sort: "STATUS", pageSize: 5,
      loadsAllPages: false)
    /// 참여 이력(시안 ⑧-0): 담은 활동 전부를 날짜 순으로
    static let history = Query(statuses: nil, sort: "DATE", pageSize: 100, loadsAllPages: true)
  }

  /// 이어 받다가 멈추는 쪽 수(서버 한도 100 × 이만큼). 응답이 이상해도 끝없이 받지 않는다
  private static let maxPages = 10

  let query: Query
  private(set) var status: Status = .idle
  private(set) var items: [MyActivity] = []
  private(set) var failureMessage: String?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var loadedFor: String?

  init(query: Query = .home) {
    self.query = query
  }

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
    // 기다리는 화면이 취소돼도 요청은 끝까지 간다
    let result: Result<[MyActivity], any Error> = await Task {
      do {
        return .success(try await fetchAll(using: session))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation, session.userID == userID else { return true }
    switch result {
    case .success(let received):
      items = received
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

  /// 첫 쪽, 그리고 `loadsAllPages`면 모두 받을 때까지 이어서. 쪽을 넘기는 사이 분이 바뀌면 항목이 겹치거나 빠질 수 있다(서버 문서)고 해서 id로 중복을 거른다
  private func fetchAll(using session: SessionStore) async throws -> [MyActivity] {
    var received: [MyActivity] = []
    var seen: Set<String> = []
    for page in 0..<(query.loadsAllPages ? Self.maxPages : 1) {
      var queryItems = [
        URLQueryItem(name: "sort", value: query.sort),
        URLQueryItem(name: "page", value: String(page)),
        URLQueryItem(name: "size", value: String(query.pageSize)),
      ]
      if let statuses = query.statuses {
        queryItems.append(URLQueryItem(name: "status", value: statuses))
      }
      let request = APIRequest(method: .get, path: "/v1/my-activities", query: queryItems)
      let result = try await session.send(request, as: MyActivityPage.self)
      received += result.items.filter { seen.insert($0.id).inserted }
      if result.items.count < query.pageSize || received.count >= result.totalCount { break }
    }
    return received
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
