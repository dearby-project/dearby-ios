import Foundation
import Observation

/// 내 활동 목록(`GET /v1/my-activities`, 로그인 필요, 서버 participation.md). 응답의 칸(상태 · 다음 일정 · 해석된 값)은
/// `MyActivity`가 모두 읽고, 행은 그것으로 그린다. 요청은 `Query`가 정한다: 홈 묶음(상태 순, 첫 쪽만), 참여 이력(날짜 순, 모든 쪽),
/// 내 프로필 활동 탭(`GET /v1/profiles/me/activities`). 로그인 상태가 바뀌면 부르는 쪽이 `load`나 `reset`을 부른다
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
  enum Query: Sendable {
    /// 홈 묶음(시안 14): 참여 중 · 대기 중 · 선발 중을 상태 순으로 첫 쪽(스무 건)만 받아 지원 중 · 참가 중 카드로 나눈다.
    /// 끝난 활동과 찜은 넣지 않는다(찜 포함 여부는 서버 문서 "정할 것"에 열려 있다)
    case home
    /// 참여 이력(시안 ⑧-0): 담은 활동 전부를 날짜 순으로 모든 쪽. 한 사용자가 담는 활동은 수십 건이라(서버 문서) 한 번에 모두 받는다
    case history
    /// 내 프로필 활동 탭(시안 ㉗-a, `GET /v1/profiles/me/activities`): 참가자인 활동만. 서버 순서대로 참여 중 · 대기 중이 먼저,
    /// 활동 기간이 끝난 지난 활동이 뒤에 이어진다(`status`가 `ENDED`인 것이 지난 활동)
    case profile

    fileprivate var statuses: String? { self == .home ? "PARTICIPATING,WAITING,SELECTING" : nil }
    fileprivate var sort: String { self == .home ? "STATUS" : "DATE" }
    fileprivate var pageSize: Int { self == .home ? 20 : 100 }
  }

  /// 이어 받다가 멈추는 쪽 수(서버 한도 100 × 이만큼). 응답이 이상해도 끝없이 받지 않는다
  private static let maxPages = 10

  let query: Query
  private(set) var status: Status = .idle
  /// 서버 순서 그대로의 활동 줄과 개인 기록(지난 활동 추가, 서버 participation.md). 홈 묶음 · 시간표 · 활동 고르기는 `items`만 쓴다
  private(set) var entries: [MyActivityEntry] = []
  private(set) var failureMessage: String?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var loadedFor: String?

  /// 활동 줄만(개인 기록은 활동이 없어 뺀다)
  var items: [MyActivity] { entries.compactMap(\.activity) }

  init(query: Query = .home) {
    self.query = query
  }

  /// 다시 받는다. 실패했으면 false. 받는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다(true)
  /// 보이던 목록은 실패해도 그대로 둔다
  @discardableResult
  func load(using session: SessionStore) async -> Bool {
    #if DEBUG
      if DebugFixtures.isOn {
        // `DEARBY_FIXTURE_MINE=home`: 홈의 지원 중 · 참가 중 카드를 보는 가짜 내 활동(`DebugHomeFixtures`)
        if query == .home || query == .history, DebugFixtures.value("MINE") == "home" {
          entries =
            DebugFixtures.decode(DebugFixtures.homeMyActivities, as: MyActivityPage.self).entries
        }
        // `DEARBY_FIXTURE_PAST=records`: 개인 기록과 "참여했어요" 기록이 섞인 가짜 내 활동(`DebugPastActivityFixtures`)
        if DebugFixtures.value("PAST") != nil {
          entries = DebugPastActivityFixtures.entries(for: query)
        }
        status = .loaded
        return true
      }
    #endif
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
    let result: Result<[MyActivityEntry], any Error> = await Task {
      do {
        return .success(try await fetchAll(using: session))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation, session.userID == userID else { return true }
    switch result {
    case .success(let received):
      entries = received
      loadedFor = userID
      status = .loaded
      failureMessage = nil
      return true
    case .failure(let error):
      if entries.isEmpty {
        status = .failed
        failureMessage = LoadFailure.message(for: error, subject: "내 활동")
      }
      return false
    }
  }

  /// 첫 쪽, 그리고 참여 이력이면 모두 받을 때까지 이어서. 쪽을 넘기는 사이 분이 바뀌면 항목이 겹치거나 빠질 수 있다(서버 문서)고 해서 id로 중복을 거른다
  private func fetchAll(using session: SessionStore) async throws -> [MyActivityEntry] {
    var received: [MyActivityEntry] = []
    var seen: Set<String> = []
    if query == .profile {
      let profile = try await session.send(
        APIRequest(method: .get, path: "/v1/profiles/me/activities"), as: ProfileActivities.self)
      return profile.participating + profile.past
    }
    for page in 0..<(query == .history ? Self.maxPages : 1) {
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
      received += result.entries.filter { seen.insert($0.id).inserted }
      if result.entries.count < query.pageSize || received.count >= result.totalCount { break }
    }
    return received
  }

  /// 한 활동의 내 활동을 서버가 돌려준 것으로 바꾼다(선발 결과를 남긴 뒤)
  func replace(_ item: MyActivity) {
    if let index = entries.firstIndex(where: { $0.activity?.activityId == item.activityId }) {
      entries[index] = .activity(item)
    }
  }

  /// 서버가 돌려준 내 활동으로 바꾸고, 목록에 없던 활동이면 끝에 더한다("참여했어요"를 누른 뒤)
  func upsert(_ item: MyActivity) {
    if let index = entries.firstIndex(where: { $0.activity?.activityId == item.activityId }) {
      entries[index] = .activity(item)
    } else {
      entries.append(.activity(item))
    }
  }

  /// 그 활동의 기록이 지워졌다("참여했어요" 거두기 · 요청 취소)
  func remove(activityID: String) {
    entries.removeAll { $0.activity?.activityId == activityID }
  }

  /// 로그아웃: 목록을 비우고 받던 답은 버린다
  func reset() {
    generation += 1
    loadedFor = nil
    status = .idle
    entries = []
    failureMessage = nil
  }
}

/// `GET /v1/profiles/me/activities`: 쪽이 없다(모두 준다)
nonisolated private struct ProfileActivities: Decodable, Sendable {
  let participating: [MyActivityEntry]
  let past: [MyActivityEntry]
}
