import Foundation
import Observation

/// 발견 목록 하나(`GET /v1/discover/activities?recruitmentStatus=&fieldId=`): 홈의 "지원할 수 있는 활동"(`OPEN`),
/// 발견의 "곧 모집해요"(`UPCOMING`), 분야를 고른 동안의 "{분야} 활동"(모집 중 먼저, 이어서 모집 예정)이 하나씩 가진다.
/// * 서버 순서를 그대로 두고 `nextCursor`로 이어 받는다. 쪽을 넘기는 사이 줄이 자리를 바꿔 겹칠 수 있어 id로 거른다
/// * 로그인했으면 토큰을 붙여 줄마다 "열리면 알림"을 걸었는지 함께 받는다. 로그아웃이면 토큰 없이 부른다
/// * 새로 고침과 이어 받기는 세대 번호로 맞추고, 보이던 목록은 새로 고침이 실패해도 그대로 둔다(`ActivityFeedStore`와 같다)
@Observable
final class DiscoverFeedStore {
  enum Status: Equatable {
    case idle
    case loading
    case loaded
    case failed
  }

  let recruitmentStatus: RecruitmentStatus?
  /// 분야(태그 id). 바꾸면 처음부터 다시 받는다
  private(set) var fieldID: String?
  let pageSize: Int
  /// 지난 시리즈(`CLOSED`)를 떼고 받는다. 모집 중 · 예정만 보여야 하는 목록(조직의 주변 활동)이 켠다.
  /// 서버가 `recruitmentStatus`를 하나만 받아 받은 뒤 거른다
  let excludesPast: Bool
  /// 위치 조건의 쿼리(`near` · `nearOrganizationId` · `radiusKm` · `region` · `online` · `sort`, 서버 region-field.md "지역 색인")
  private(set) var locationQuery: [URLQueryItem]
  private(set) var status: Status = .idle
  private(set) var lines: [DiscoverLine] = []
  /// 조건에 맞는 줄의 전체 수
  private(set) var totalCount = 0
  private(set) var moreState: LoadMoreState = .idle
  private(set) var failureMessage: String?
  /// 내가 팔로우한 시리즈(프로그램) id. 지난 시리즈 줄의 "시리즈 팔로우" 단추가 쓴다(로그인했고 지난 시리즈 줄이 있을 때만 받는다)
  private(set) var followedProgramIDs: Set<String> = []
  private(set) var busyFollowIDs: Set<String> = []

  @ObservationIgnored private var nextCursor: String?
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var loadedFor: String?
  @ObservationIgnored private var loadedAt: Date?

  init(
    recruitmentStatus: RecruitmentStatus? = nil, fieldID: String? = nil, pageSize: Int = 20,
    excludesPast: Bool = false, locationQuery: [URLQueryItem] = []
  ) {
    self.excludesPast = excludesPast
    self.recruitmentStatus = recruitmentStatus
    self.fieldID = fieldID
    self.pageSize = pageSize
    self.locationQuery = locationQuery
  }

  var activities: [ActivitySummary] { lines.map(\.activity) }
  var hasMore: Bool { nextCursor != nil }

  /// 분야를 바꾼다(같으면 그대로). 보이던 줄을 비우고 처음부터 받는다
  func select(fieldID: String?, using session: SessionStore) async {
    guard fieldID != self.fieldID else { return }
    self.fieldID = fieldID
    lines = []
    totalCount = 0
    nextCursor = nil
    status = .idle
    await refresh(using: session)
  }

  /// 위치 조건을 바꾼다. 보이던 줄을 비우고 처음부터 받는다
  func select(locationQuery: [URLQueryItem], using session: SessionStore) async {
    self.locationQuery = locationQuery
    lines = []
    totalCount = 0
    nextCursor = nil
    status = .idle
    await refresh(using: session)
  }

  /// 화면이 나타날 때: 처음이거나 실패했거나 계정이 바뀌었거나 5분이 지났을 때만 받는다
  func loadIfNeeded(using session: SessionStore) async {
    switch status {
    case .loading: return
    case .idle, .failed: break
    case .loaded:
      let isStale = loadedAt.map { Date.now.timeIntervalSince($0) > 300 } ?? true
      guard isStale || loadedFor != session.userID else { return }
    }
    await refresh(using: session)
  }

  /// 처음부터 다시 받는다. 실패했으면 false
  @discardableResult
  func refresh(using session: SessionStore) async -> Bool {
    generation += 1
    let started = generation
    moreState = .idle
    if lines.isEmpty { status = .loading }
    let userID = session.userID
    let result = await fetch(cursor: nil, using: session)
    guard started == generation else { return true }
    switch result {
    case .success(let page):
      lines = Self.unique(page.items, excluding: [])
      totalCount = page.totalCount
      nextCursor = page.nextCursor
      status = .loaded
      failureMessage = nil
      loadedFor = userID
      loadedAt = .now
      await loadFollowsIfNeeded(using: session)
      return true
    case .failure(let error):
      if lines.isEmpty {
        status = .failed
        failureMessage = LoadFailure.message(for: error, subject: "활동")
      }
      return false
    }
  }

  /// 다음 쪽을 이어 받는다
  func loadMore(using session: SessionStore) async {
    guard status == .loaded, let cursor = nextCursor, moreState == .idle else { return }
    moreState = .loading
    let started = generation
    let result = await fetch(cursor: cursor, using: session)
    guard started == generation else { return }
    switch result {
    case .success(let page):
      lines += Self.unique(page.items, excluding: Set(lines.map(\.id)))
      totalCount = page.totalCount
      nextCursor = page.nextCursor
      moreState = .idle
      await loadFollowsIfNeeded(using: session)
    case .failure:
      moreState = .failed
    }
  }

  func retryLoadMore(using session: SessionStore) async {
    guard moreState == .failed else { return }
    moreState = .idle
    await loadMore(using: session)
  }

  /// "열리면 알림"을 걸거나 푼 줄을 바로 맞춘다
  func setAlert(_ alerted: Bool, activityID: String) {
    guard let index = lines.firstIndex(where: { $0.id == activityID }) else { return }
    lines[index].recruitmentAlert = alerted
  }

  /// 지난 시리즈 줄이 있으면 내 팔로우(`GET /v1/follows/me`)를 받아 단추의 처음 상태를 맞춘다. 받지 못하면 모두 "팔로우 안 함"으로 둔다
  private func loadFollowsIfNeeded(using session: SessionStore) async {
    guard session.userID != nil, lines.contains(where: { $0.activity.recruitmentStatus == .closed })
    else { return }
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    if let follows: MyFollows = try? await session.send(
      APIRequest(method: .get, path: "/v1/follows/me"))
    {
      followedProgramIDs = Set(follows.programs.map(\.id))
    }
  }

  /// 지난 시리즈 줄의 "시리즈 팔로우"를 걸거나 푼다(`PUT` · `DELETE /v1/program-follows/{programId}`, 맞춤 대기열의 모집 마감 카드와 같다).
  /// 먼저 바꿔 보이고 실패하면 되돌린다. 실패했으면 알릴 문구를 돌려준다
  func toggleProgramFollow(programID: String, using session: SessionStore) async -> String? {
    guard !busyFollowIDs.contains(programID) else { return nil }
    let target = FollowTarget.program(programID)
    let turnsOn = !followedProgramIDs.contains(programID)
    if turnsOn {
      followedProgramIDs.insert(programID)
    } else {
      followedProgramIDs.remove(programID)
    }
    busyFollowIDs.insert(programID)
    defer { busyFollowIDs.remove(programID) }
    #if DEBUG
      if DebugFixtures.isOn { return nil }
    #endif
    do {
      try await session.send(APIRequest(method: turnsOn ? .put : .delete, path: target.path))
      return nil
    } catch {
      if turnsOn {
        followedProgramIDs.remove(programID)
      } else {
        followedProgramIDs.insert(programID)
      }
      if case SessionError.signedOut = error { return nil }
      return FollowLabels.failureMessage(for: error, target: target, cancelling: !turnsOn)
    }
  }

  private static func unique(_ items: [DiscoverLine], excluding seen: Set<String>)
    -> [DiscoverLine]
  {
    var seen = seen
    return items.filter { seen.insert($0.id).inserted }
  }

  /// 한 쪽을 받는다. 지난 시리즈를 떼는 목록(`excludesPast`)은 거르고 남은 줄이 쪽 크기에 모자라면 다음 쪽을 이어 받아 채운다
  /// (거리순처럼 지난 시리즈가 뒤에만 몰리지 않는 정렬에서도 빈 쪽 때문에 이어 받기가 멈추지 않게 한다. 최대 8번)
  private func fetch(cursor: String?, using session: SessionStore) async -> Result<
    DiscoverPage, any Error
  > {
    guard excludesPast else { return await fetchPage(cursor: cursor, using: session) }
    var kept: [DiscoverLine] = []
    var next = cursor
    var total = 0
    for _ in 0..<8 {
      switch await fetchPage(cursor: next, using: session) {
      case .failure(let error):
        return .failure(error)
      case .success(let page):
        kept += page.items.filter { $0.activity.recruitmentStatus != .closed }
        next = page.nextCursor
        total = page.totalCount
      }
      if kept.count >= pageSize || next == nil { break }
    }
    return .success(DiscoverPage(items: kept, nextCursor: next, total: total))
  }

  private func fetchPage(cursor: String?, using session: SessionStore) async -> Result<
    DiscoverPage, any Error
  > {
    #if DEBUG
      if DebugFixtures.isOn { return .success(fixturePage()) }
    #endif
    var query = [URLQueryItem(name: "size", value: String(pageSize))]
    if let recruitmentStatus {
      query.append(URLQueryItem(name: "recruitmentStatus", value: recruitmentStatus.rawValue))
    }
    if let fieldID { query.append(URLQueryItem(name: "fieldId", value: fieldID)) }
    query += locationQuery
    if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
    let request = APIRequest(method: .get, path: "/v1/discover/activities", query: query)
    // 기다리는 화면이 취소돼도 요청은 끝까지 간다
    return await Task {
      do {
        if session.userID != nil {
          do {
            return .success(try await session.send(request, as: DiscoverPage.self))
          } catch SessionError.signedOut {
            // 그사이 로그아웃됐다: 토큰 없이 받는다
          }
        }
        return .success(try await session.sendPublic(request, as: DiscoverPage.self))
      } catch {
        return .failure(error)
      }
    }.value
  }

  #if DEBUG
    /// 가짜 상태: 문서 모양의 줄을 조건(모집 상태 · 분야)으로 거르고 쪽 크기만큼 준다
    private func fixturePage() -> DiscoverPage {
      let all = DebugFixtures.decode(DebugFixtures.discoverLines, as: DiscoverPage.self)
      let matched = all.items.filter { line in
        (recruitmentStatus == nil || line.activity.recruitmentStatus == recruitmentStatus)
          && (fieldID == nil || line.activity.program.tags.contains { $0.id == fieldID })
      }
      let empty = DebugFixtures.value("DISCOVER") == "empty"
      var items = empty ? [] : Array(matched.prefix(pageSize))
      // 거리 조건이면 줄마다 거리를 붙인다
      if locationQuery.contains(where: { $0.name == "near" || $0.name == "nearOrganizationId" }) {
        for index in items.indices { items[index].distanceKm = 0.8 + 1.7 * Double(index) }
      }
      return DiscoverPage(items: items, total: matched.count)
    }
  #endif
}

extension DiscoverPage {
  fileprivate init(items: [DiscoverLine], nextCursor: String? = nil, total: Int) {
    self.items = items
    self.nextCursor = nextCursor
    totalCount = total
  }
}

/// 발견의 분야 칩과 조직 묶음(`GET /v1/fields?recruiting=true`, `GET /v1/discover/organizations?fieldId=`). 둘 다 토큰 없이 부른다.
/// 분야는 한 번 받고, 조직은 고른 분야가 바뀔 때마다 다시 받는다. 받지 못한 묶음은 비워 둔다(화면이 그 묶음을 그리지 않는다)
@Observable
final class DiscoverBrowseStore {
  private(set) var fields: [DiscoverField] = []
  private(set) var organizations: [DiscoverOrganization] = []
  @ObservationIgnored private var generation = 0

  func loadFields(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        fields =
          DebugFixtures.value("DISCOVER") == "empty"
          ? []
          : DebugFixtures.decode(DebugFixtures.discoverFields, as: DiscoverFieldList.self).items
        return
      }
    #endif
    let request = APIRequest(
      method: .get, path: "/v1/fields", query: [URLQueryItem(name: "recruiting", value: "true")])
    if let list = try? await session.sendPublic(request, as: DiscoverFieldList.self) {
      fields = list.items
    }
  }

  func loadOrganizations(fieldID: String?, using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        let list = DebugFixtures.decode(
          DebugFixtures.discoverOrganizations, as: DiscoverOrganizationList.self
        ).items
        organizations =
          DebugFixtures.value("DISCOVER") == "empty"
          ? [] : fieldID == nil ? list : Array(list.prefix(2))
        return
      }
    #endif
    var query = [URLQueryItem(name: "size", value: "100")]
    if let fieldID { query.append(URLQueryItem(name: "fieldId", value: fieldID)) }
    let request = APIRequest(method: .get, path: "/v1/discover/organizations", query: query)
    let list = try? await session.sendPublic(request, as: DiscoverOrganizationList.self)
    guard started == generation else { return }
    organizations = list?.items ?? []
  }
}
