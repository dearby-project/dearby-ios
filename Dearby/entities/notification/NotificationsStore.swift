import Foundation
import Observation

/// 내 알림(서버 notification.md "내 알림"): 홈 종 배지의 안 읽은 수와 알림 목록. 앱에 하나 있고 홈 · 알림 목록 · 푸시가 함께 쓴다.
/// 목록은 최신순으로 20개씩 받고 끝에서 이어 받는다(쪽 사이에 새 알림이 오면 밀리니 id로 겹친 것을 거른다).
/// 읽음은 누른 알림만 한다(목록을 연다고 모두 읽음으로 하지 않는다). 모두 읽음은 목록 화면의 단추가 부른다
@Observable
final class NotificationsStore {
  enum Status: Equatable {
    case idle
    case loading
    case loaded
    case failed
  }

  private(set) var status: Status = .idle
  private(set) var items: [AppNotification] = []
  private(set) var unreadCount = 0
  private(set) var failureMessage: String?
  private(set) var more: LoadMoreState = .idle
  private(set) var hasMore = false
  @ObservationIgnored private var nextPage = 0
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var loadedFor: String?

  private static let pageSize = 20

  /// 종 배지의 수만 다시 받는다(목록은 받지 않는다). 받지 못하면 보이던 수를 둔다
  func refreshUnreadCount(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        if status != .loaded { unreadCount = Self.fixturePage.items.count(where: \.isUnread) }
        return
      }
    #endif
    guard let userID = session.userID else { return reset() }
    let count: NotificationUnreadCount? = try? await session.send(
      APIRequest(method: .get, path: "/v1/notifications/me/unread-count"))
    guard let count, session.userID == userID else { return }
    unreadCount = count.unreadCount
  }

  /// 첫 쪽부터 다시 받는다. 실패하면 보이던 목록은 그대로 두고 false
  @discardableResult
  func load(using session: SessionStore) async -> Bool {
    #if DEBUG
      if DebugFixtures.isOn {
        let page = DebugFixtures.value("NOTIFICATIONS") == "empty" ? [] : Self.fixturePage.items
        if status != .loaded { items = page }
        unreadCount = items.count(where: \.isUnread)
        status = .loaded
        return true
      }
    #endif
    guard let userID = session.userID else {
      reset()
      return true
    }
    if loadedFor != userID { reset() }
    generation += 1
    let started = generation
    if status != .loaded { status = .loading }
    async let page = Self.fetch(page: 0, using: session)
    async let count: NotificationUnreadCount? = try? await session.send(
      APIRequest(method: .get, path: "/v1/notifications/me/unread-count"))
    let (result, unread) = await (page, count)
    guard started == generation, session.userID == userID else { return true }
    switch result {
    case .success(let page):
      items = Self.unique(page.items)
      hasMore = page.items.count == Self.pageSize && items.count < page.totalCount
      nextPage = 1
      more = .idle
      loadedFor = userID
      status = .loaded
      failureMessage = nil
      unreadCount = unread?.unreadCount ?? items.count(where: \.isUnread)
      return true
    case .failure(let error):
      if status != .loaded {
        status = .failed
        failureMessage = Self.failureMessage(for: error)
      }
      return false
    }
  }

  /// 목록 끝이 보이면 다음 쪽을 받는다. 실패하면 줄의 다시 시도를 누를 때까지 멈춘다
  func loadMore(using session: SessionStore) async {
    guard status == .loaded, hasMore, more != .loading, let userID = session.userID else { return }
    more = .loading
    let started = generation
    let result = await Self.fetch(page: nextPage, using: session)
    guard started == generation, session.userID == userID else { return }
    switch result {
    case .success(let page):
      let known = Set(items.map(\.id))
      items += page.items.filter { !known.contains($0.id) }
      nextPage += 1
      hasMore = page.items.count == Self.pageSize
      more = .idle
    case .failure:
      more = .failed
    }
  }

  /// 알림 하나를 읽음으로 한다(목록의 줄 · 시스템 알림을 눌렀을 때). 점과 배지를 먼저 지우고, 서버가 받지 못해도 되돌리지 않는다
  /// (다음에 목록을 받으면 서버 값으로 돌아온다)
  func markRead(id: String, using session: SessionStore) async {
    if let index = items.firstIndex(where: { $0.id == id }), items[index].isUnread {
      items[index].readAt = .now
      unreadCount = max(0, unreadCount - 1)
    }
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    guard session.userID != nil else { return }
    try? await session.send(
      APIRequest(method: .patch, path: "/v1/notifications/\(id)", body: NotificationReadBody()))
    // 목록에 없던 알림(푸시로 바로 연 것)이면 배지 수를 서버에서 다시 센다
    if !items.contains(where: { $0.id == id }) { await refreshUnreadCount(using: session) }
  }

  /// 안 읽은 알림을 모두 읽음으로 한다. 실패하면 false(점은 되돌린다)
  func markAllRead(using session: SessionStore) async -> Bool {
    let before = (items, unreadCount)
    let now = Date.now
    items = items.map { item in
      var item = item
      if item.isUnread { item.readAt = now }
      return item
    }
    unreadCount = 0
    #if DEBUG
      if DebugFixtures.isOn { return true }
    #endif
    do {
      try await session.send(
        APIRequest(method: .patch, path: "/v1/notifications/me", body: NotificationReadBody()))
      return true
    } catch {
      (items, unreadCount) = before
      return false
    }
  }

  func reset() {
    generation += 1
    loadedFor = nil
    status = .idle
    items = []
    unreadCount = 0
    failureMessage = nil
    more = .idle
    hasMore = false
    nextPage = 0
  }

  private static func fetch(page: Int, using session: SessionStore) async -> Result<
    NotificationPage, any Error
  > {
    // 기다리는 화면과 따로 띄워 화면을 떠나도 끝까지 받는다
    await Task {
      do {
        let page: NotificationPage = try await session.send(
          APIRequest(
            method: .get, path: "/v1/notifications/me",
            query: [
              URLQueryItem(name: "page", value: String(page)),
              URLQueryItem(name: "size", value: String(pageSize)),
            ]))
        return .success(page)
      } catch {
        return .failure(error)
      }
    }.value
  }

  private static func unique(_ items: [AppNotification]) -> [AppNotification] {
    var seen = Set<String>()
    return items.filter { seen.insert($0.id).inserted }
  }

  private static func failureMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    default: "알림을 불러오지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  #if DEBUG
    private static var fixturePage: NotificationPage {
      DebugFixtures.decode(DebugFixtures.notifications, as: NotificationPage.self)
    }
  #endif
}
