import Foundation
import Observation

/// 조직에 바로 딸린 프로그램 목록(`GET /v1/organizations/{id}/programs`, 토큰 없이). 서버의 최근 활동 순을 그대로 두고
/// 쪽(`page` 0부터, 20개)을 이어 붙인다. 개수 줄(프로그램 수 · 모집 중 · 지난 활동)은 첫 쪽부터 오는 `counts`다.
/// 세대 번호 · 구조 밖 요청 · 보이던 목록 유지는 `ActivityFeedStore`와 같다.
/// 서버 정렬이 `latestActivityDate` → 이름 → id라 쪽을 넘겨도 겹치지 않아서 중복을 거르지 않는다.
/// 더 있는지는 받은 쪽이 꽉 찼는지로 정한다
@Observable
final class OrganizationProgramsStore {
  enum Status: Equatable {
    case loading
    case loaded
    /// 처음 받기가 실패했다(보이던 목록이 있으면 실패해도 `loaded`로 둔다)
    case failed(String)
  }

  static let pageSize = 20

  private(set) var status: Status = .loading
  private(set) var items: [Program] = []
  private(set) var counts: ActivityCounts?
  private(set) var totalCount = 0
  private(set) var moreState: LoadMoreState = .idle
  private(set) var hasMore = false

  @ObservationIgnored private let id: String
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var nextPage = 0
  @ObservationIgnored private var isRefreshing = false
  @ObservationIgnored private var hasLoaded = false

  init(organizationID: String) {
    id = organizationID
  }

  /// 처음부터 다시 받는다
  func refresh(using session: SessionStore) async {
    generation += 1
    let started = generation
    isRefreshing = true
    moreState = .idle
    if !hasLoaded { status = .loading }
    let result = await fetch(page: 0, using: session)
    guard started == generation else { return }
    isRefreshing = false
    switch result {
    case .success(let page):
      items = page.items
      counts = page.activityCounts
      totalCount = page.totalCount
      nextPage = 1
      hasMore = page.items.count >= Self.pageSize
      hasLoaded = true
      status = .loaded
    case .failure(let error):
      if !hasLoaded {
        status = .failed(LoadFailure.message(for: error, subject: "프로그램"))
      }
    }
  }

  /// 목록 끝에 닿으면 다음 쪽을 이어 받는다. 새로 고침 중이거나 이미 받는 중이거나 실패 표시가 남아 있으면 하지 않는다
  func loadMore(using session: SessionStore) async {
    guard status == .loaded, hasMore, moreState == .idle, !isRefreshing else { return }
    moreState = .loading
    let started = generation
    let page = nextPage
    switch await fetch(page: page, using: session) {
    case .success(let received):
      guard started == generation else { return }
      items += received.items
      nextPage = page + 1
      hasMore = received.items.count >= Self.pageSize
      moreState = .idle
    case .failure:
      guard started == generation else { return }
      moreState = .failed
    }
  }

  /// 더 받기 실패 줄을 눌렀을 때
  func retryLoadMore(using session: SessionStore) async {
    guard moreState == .failed else { return }
    moreState = .idle
    await loadMore(using: session)
  }

  private func fetch(page: Int, using session: SessionStore) async -> Result<
    ProgramPage, any Error
  > {
    #if DEBUG
      // 가짜 상태에서는 조직이 연 프로그램이 없다(조직 화면의 다른 묶음을 보려고)
      if DebugFixtures.isOn {
        return .success(
          DebugFixtures.decode(
            #"{"items": [], "totalCount": 0, "activityCounts": {"open": 0, "upcoming": 0, "closed": 0}}"#
          ))
      }
    #endif
    let request = APIRequest(
      method: .get, path: "/v1/organizations/\(id)/programs",
      query: [
        URLQueryItem(name: "page", value: String(page)),
        URLQueryItem(name: "size", value: String(Self.pageSize)),
      ])
    return await Task {
      do {
        return .success(try await session.sendPublic(request, as: ProgramPage.self))
      } catch {
        return .failure(error)
      }
    }.value
  }
}
