import Foundation
import Observation

/// 공개 활동 목록 하나(`GET /v1/activities?recruitmentStatus=&programId=`, 토큰 없이). 홈의 "지원할 수 있는 활동"(`OPEN`)과
/// "모집 예정"(`UPCOMING`)이 하나씩 가지고, 프로그램 화면은 모집 상태 없이 그 프로그램의 활동 전부를 한 목록으로 가진다
/// (서버가 모집 중 → 모집 예정 → 지난 활동 순으로 잇는다). 서버 순서를 그대로 두고 쪽(`page` 0부터)을 이어 붙인다.
/// * 새로 고침과 더 받기는 세대 번호로 맞춘다: 새로 고침이 시작되면 늦게 오는 이전 답(더 받기 포함)은 버린다
/// * 요청은 따로 띄운 `Task`에서 하고 기다리는 쪽이 취소돼도 끝까지 간다(당겨서 새로 고침이나 탭 전환이 요청을 끊지 않게)
/// * 보이던 목록은 새로 고침이 실패해도 그대로 둔다
/// * 쪽을 넘기는 사이 분이 바뀌면 활동이 다른 묶음으로 옮겨 겹칠 수 있다(서버 문서)고 해서 id로 중복을 거른다.
///   더 있는지는 `totalCount`가 아니라 받은 쪽이 꽉 찼는지로 정한다(중복을 거르면 개수가 어긋난다)
@Observable
final class ActivityFeedStore {
  enum Status: Equatable {
    /// 아직 묻지 않았다
    case idle
    /// 처음 받는 중(보이는 목록이 없다)
    case loading
    case loaded
    /// 처음 받기가 실패했다(보이던 목록이 있으면 실패해도 `loaded`로 둔다)
    case failed
  }

  /// 한 번의 이어 받기가 새 행 없이 넘길 수 있는 쪽 수
  private static let maxPagesPerLoadMore = 3
  /// 이만큼 지나면 화면이 다시 나타날 때 새로 받는다
  static let staleAfter: TimeInterval = 300

  /// 이 목록의 모집 상태(`open` · `upcoming`). nil이면 세 묶음을 서버 순서로 이은 목록
  let recruitmentStatus: RecruitmentStatus?
  /// 있으면 그 프로그램의 활동만
  let programID: String?
  let pageSize: Int
  private(set) var status: Status = .idle
  private(set) var items: [ActivitySummary] = []
  private(set) var moreState: LoadMoreState = .idle
  /// 처음 받기가 실패했을 때 보일 문구
  private(set) var failureMessage: String?
  private(set) var hasMore = false

  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var nextPage = 0
  @ObservationIgnored private var isRefreshing = false
  @ObservationIgnored private var loadedAt: Date?

  init(recruitmentStatus: RecruitmentStatus? = nil, programID: String? = nil, pageSize: Int = 20) {
    self.recruitmentStatus = recruitmentStatus
    self.programID = programID
    self.pageSize = pageSize
  }

  /// 화면이 나타날 때: 처음이거나 실패했거나 오래됐을 때만 받는다(상세에서 돌아올 때마다 목록 순서가 바뀌지 않게)
  func loadIfNeeded(using session: SessionStore) async {
    switch status {
    case .loading: return
    case .idle, .failed: break
    case .loaded:
      guard let loadedAt, Date.now.timeIntervalSince(loadedAt) > Self.staleAfter else { return }
    }
    await refresh(using: session)
  }

  /// 처음부터 다시 받는다. 실패했으면 false(다른 새로 고침이 이어받아 이 답을 버린 경우는 true)
  @discardableResult
  func refresh(using session: SessionStore) async -> Bool {
    generation += 1
    let started = generation
    isRefreshing = true
    moreState = .idle
    if items.isEmpty { status = .loading }
    let result = await fetch(page: 0, using: session)
    guard started == generation else { return true }
    isRefreshing = false
    switch result {
    case .success(let page):
      items = Self.unique(page.items, excluding: [])
      nextPage = 1
      hasMore = page.items.count >= pageSize
      status = .loaded
      failureMessage = nil
      loadedAt = .now
      return true
    case .failure(let error):
      if items.isEmpty {
        status = .failed
        failureMessage = LoadFailure.message(for: error, subject: "활동")
      }
      return false
    }
  }

  /// 목록 끝에 닿으면 다음 쪽을 이어 받는다. 새로 고침 중이거나 이미 받는 중이거나 실패 표시가 남아 있으면 하지 않는다.
  /// 받은 쪽이 전부 이미 있는 활동이면(쪽 사이에서 옮겨 겹침) 새 행이 안 생겨 끝 행이 다시 나타나지 않으니 바로 다음 쪽을 이어 받는다
  func loadMore(using session: SessionStore) async {
    guard status == .loaded, hasMore, moreState == .idle, !isRefreshing else { return }
    moreState = .loading
    let started = generation
    for _ in 0..<Self.maxPagesPerLoadMore {
      let page = nextPage
      let result = await fetch(page: page, using: session)
      guard started == generation else { return }
      switch result {
      case .success(let received):
        let added = Self.unique(received.items, excluding: Set(items.map(\.id)))
        items += added
        nextPage = page + 1
        hasMore = received.items.count >= pageSize
        if !added.isEmpty || !hasMore {
          moreState = .idle
          return
        }
      case .failure:
        moreState = .failed
        return
      }
    }
    moreState = .idle
  }

  /// 더 받기 실패 줄을 눌렀을 때
  func retryLoadMore(using session: SessionStore) async {
    guard moreState == .failed else { return }
    moreState = .idle
    await loadMore(using: session)
  }

  private static func unique(_ items: [ActivitySummary], excluding seen: Set<String>)
    -> [ActivitySummary]
  {
    var seen = seen
    return items.filter { seen.insert($0.id).inserted }
  }

  private func fetch(page: Int, using session: SessionStore) async -> Result<
    ActivityPage, any Error
  > {
    var query = [
      URLQueryItem(name: "page", value: String(page)),
      URLQueryItem(name: "size", value: String(pageSize)),
    ]
    if let recruitmentStatus {
      query.append(URLQueryItem(name: "recruitmentStatus", value: recruitmentStatus.rawValue))
    }
    if let programID { query.append(URLQueryItem(name: "programId", value: programID)) }
    #if DEBUG
      // 가짜 상태: 가짜 활동 줄의 프로그램이면 그 줄들로 그린다
      if DebugFixtures.isOn, let programID, programID.hasPrefix("b0000000-") {
        return .success(DebugFixtures.activities(programID: programID))
      }
    #endif
    let request = APIRequest(method: .get, path: "/v1/activities", query: query)
    // 기다리는 화면이 취소돼도 요청은 끝까지 간다
    return await Task {
      do {
        return .success(try await session.sendPublic(request, as: ActivityPage.self))
      } catch {
        return .failure(error)
      }
    }.value
  }
}
