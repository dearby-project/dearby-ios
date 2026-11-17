import Foundation
import Observation

// 관심 표시한 활동(서버 recommendation.md "관심 표시한 활동", 계약 02 "맞춤 대기열의 추천")

/// 관심 있어요를 남긴 활동 한 줄. `activity` · `program` · `fields`는 대기열 항목의 같은 칸과 같은 모양이다
nonisolated struct LikedActivity: Decodable, Hashable, Identifiable, Sendable {
  let activity: ActivitySummary
  let program: Program
  let fields: [ProgramTag]
  /// 관심 있어요를 남긴 때(같은 반응을 다시 남기면 새로 된다)
  let likedAt: Date

  var id: String { activity.id }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activity = try container.decode(ActivitySummary.self, forKey: .activity)
    program = try container.decodeIfPresent(Program.self, forKey: .program) ?? activity.program
    fields = try container.decodeIfPresent([ProgramTag].self, forKey: .fields) ?? []
    likedAt = try container.decode(Date.self, forKey: .likedAt)
  }

  private enum CodingKeys: String, CodingKey {
    case activity, program, fields, likedAt
  }
}

/// `GET /v1/me/liked-activities`의 한 쪽
nonisolated struct LikedActivityPage: Decodable, Sendable {
  let items: [LikedActivity]
  let nextCursor: String?
  let totalCount: Int
}

/// 내 프로필의 "관심 표시한 활동": 최근 관심 순으로 20개씩 받고 끝에서 이어 받는다(`nextCursor`를 뜻을 읽지 않고 그대로 돌려보낸다).
/// 관심을 취소하면(`DELETE /v1/me/recommendation-signals?activityId=&kind=LIKE`) 그 줄을 바로 뺀다. 실패하면 되돌린다
@Observable
final class LikedActivitiesStore {
  enum Status: Equatable {
    case idle
    case loading
    case loaded
    case failed
  }

  private static let pageSize = 20

  private(set) var status = Status.idle
  private(set) var items: [LikedActivity] = []
  private(set) var totalCount = 0
  private(set) var moreState = LoadMoreState.idle
  private(set) var failureMessage: String?
  @ObservationIgnored private var nextCursor: String?
  @ObservationIgnored private var generation = 0

  var hasMore: Bool { nextCursor != nil }

  /// 처음부터 다시 받는다. 보이던 목록은 실패해도 그대로 둔다
  @discardableResult
  func load(using session: SessionStore) async -> Bool {
    generation += 1
    let started = generation
    if items.isEmpty { status = .loading }
    do {
      let page = try await fetch(cursor: nil, using: session)
      guard started == generation else { return true }
      items = page.items
      totalCount = page.totalCount
      nextCursor = page.nextCursor
      moreState = .idle
      status = .loaded
      failureMessage = nil
      return true
    } catch {
      guard started == generation else { return true }
      if items.isEmpty {
        status = .failed
        failureMessage = LoadFailure.message(for: error, subject: "관심 표시한 활동")
      }
      return false
    }
  }

  func loadMore(using session: SessionStore) async {
    guard status == .loaded, let cursor = nextCursor, moreState == .idle else { return }
    moreState = .loading
    let started = generation
    do {
      let page = try await fetch(cursor: cursor, using: session)
      guard started == generation else { return }
      let known = Set(items.map(\.id))
      items += page.items.filter { !known.contains($0.id) }
      totalCount = page.totalCount
      nextCursor = page.nextCursor
      moreState = .idle
    } catch {
      guard started == generation else { return }
      moreState = .failed
    }
  }

  func retryLoadMore(using session: SessionStore) async {
    guard moreState == .failed else { return }
    moreState = .idle
    await loadMore(using: session)
  }

  /// 관심 취소: 줄을 바로 빼고 서버에 보낸다. 실패하면 제자리에 되돌리고 false
  func unlike(_ item: LikedActivity, using session: SessionStore) async -> Bool {
    guard let index = items.firstIndex(of: item) else { return true }
    items.remove(at: index)
    totalCount = max(0, totalCount - 1)
    #if DEBUG
      if DebugFixtures.isOn { return true }
    #endif
    do {
      try await session.send(
        APIRequest(
          method: .delete, path: "/v1/me/recommendation-signals",
          query: [
            URLQueryItem(name: "activityId", value: item.id),
            URLQueryItem(name: "kind", value: QueueSignal.like.rawValue),
          ]))
      return true
    } catch {
      items.insert(item, at: min(index, items.count))
      totalCount += 1
      return false
    }
  }

  func reset() {
    generation += 1
    status = .idle
    items = []
    totalCount = 0
    nextCursor = nil
    moreState = .idle
    failureMessage = nil
  }

  private func fetch(cursor: String?, using session: SessionStore) async throws -> LikedActivityPage
  {
    #if DEBUG
      if DebugFixtures.isOn { return try fixturePage(cursor: cursor) }
    #endif
    var query = [URLQueryItem(name: "size", value: String(Self.pageSize))]
    if let cursor { query.append(URLQueryItem(name: "cursor", value: cursor)) }
    let request = APIRequest(method: .get, path: "/v1/me/liked-activities", query: query)
    // 기다리는 화면이 취소돼도 요청은 끝까지 간다
    return try await Task { try await session.send(request, as: LikedActivityPage.self) }.value
  }
}
