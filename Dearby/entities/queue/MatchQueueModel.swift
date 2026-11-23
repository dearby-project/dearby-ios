import Foundation
import Observation

/// 맞춤 대기열(서버 recommendation.md, 웹 `features/match-queue`). 앱에 하나이고 홈 · 발견의 진입 카드와 전체 화면 커버가 함께 쓴다.
/// 카드 목록은 서버의 오늘 묶음(`GET /v1/discover/queue`)이고, 여기는 어디를 보고 있는지와 받아 둔 묶음을 반응대로 바로 고쳐 그리는 일을 맡는다
/// (응답을 기다리지 않고 고치고, 서버에는 순서대로 보낸다). 계정이 바뀌면 `reset()`으로 비운다.
/// 흐름: 진입 화면(오늘 아직 반응이 없고 이번에 처음 들어올 때만) → 카드(세로 9:16, 위아래로 한 장씩) → 끝 화면(마지막 카드 아래 한 장)
@Observable
final class MatchQueueModel {
  enum Status: Equatable {
    case idle
    case loading
    case loaded
    case failed
  }

  /// 끝 화면 쪽의 `position` 값
  static let endID = "queue-end"
  /// 건너뛰기를 `SKIP_EARLY`로 보는 시간
  static let earlySkipWithin: TimeInterval = 3
  /// 오늘 묶음을 처음 만들 때와 다음 묶음을 받을 때의 수(서버 기본값과 같다, 1~30)
  private static let size = 10

  private(set) var status = Status.idle
  private(set) var failureMessage: String?
  private(set) var items: [QueueItem] = []
  /// 프로필이나 기록을 썼는지. `false`면 마감이 가까운 순이다
  private(set) var isPersonalized = true
  /// 전체 화면 커버가 열려 있는지
  private(set) var isOpen = false
  /// 진입 화면을 보이는 중인지
  private(set) var showsIntro = false
  /// 이번에 진입 화면을 이미 지났는지. 보다 말고 다시 들어오면 카드로 바로 간다
  private(set) var entered = false
  /// 끝 화면의 닫기 단추 글(홈에서 열었으면 "홈으로", 발견에서 열었으면 "닫기")
  private(set) var closeTitle = "홈으로"
  /// 시리즈(프로그램) 화면 시트가 열려 있는지
  var isSheetOpen = false
  /// 세로로 넘기는 쪽: 지금 카드의 시리즈 id, 끝 화면이면 `endID`. 스크롤 위치와 묶여 있다
  var position: String?
  /// 다음 묶음을 받는 중 · 받지 못함 · 받았지만 고를 것이 하나도 없었음
  private(set) var isRefilling = false
  private(set) var refillFailed = false
  private(set) var isExhausted = false
  var toast: ToastMessage?
  /// 열리면 알림 · 시리즈 팔로우를 보내는 중인 대상(`alert:<대표 활동 id>` · `follow:<시리즈 id>`). 그동안 단추를 막는다
  private(set) var busyToggles: Set<String> = []

  @ObservationIgnored private var loadedFor: String?
  @ObservationIgnored private var loadedAt: Date?
  @ObservationIgnored private var generation = 0
  /// 마지막으로 넘김이 멈춘 쪽(떠난 카드에 남길 반응을 가리는 기준)
  @ObservationIgnored private var committed: String?
  @ObservationIgnored private var shownAt = Date.now
  /// 이미 반응을 남기며 넘긴 카드(떠날 때 `COMPLETE` · `SKIP_EARLY`를 더 남기지 않는다)
  @ObservationIgnored private var reactedOnLeave: Set<String> = []
  /// 이 기기에서 이번에 본 것으로 센 반응을 남긴 카드(시리즈 id. 관심 취소가 본 수에서 빼도 되는지 가린다)
  @ObservationIgnored private var otherReactions: Set<String> = []
  /// 날아간 뒤에 묶음에서 뺄 카드
  @ObservationIgnored private var pendingRemoval: (id: String, programID: String?)?
  /// 서버로 보내는 순서를 지키려고 앞의 요청이 끝나면 보낸다
  @ObservationIgnored private var outbox: Task<Void, Never>?
  #if DEBUG
    /// 가짜 상태에서 다음 묶음을 받은 횟수(`DebugQueueFixtures`)
    @ObservationIgnored var fixtureRefills = 0
  #endif

  // MARK: 읽기

  var total: Int { items.count }
  var seen: Int { items.count(where: \.seen) }
  var isAtEnd: Bool { position == Self.endID }

  /// 지금 카드. 끝 화면이면 nil
  var current: QueueItem? { items.first { $0.id == position } }

  /// 화면 위쪽 "3 / 7"의 앞 숫자. 끝 화면은 전체 / 전체
  var displayPosition: Int {
    if isAtEnd { return total }
    return (items.firstIndex { $0.id == position } ?? 0) + 1
  }

  /// 홈 · 발견 진입 카드의 둘째 줄
  var entrySubtitle: String {
    switch status {
    case .idle, .loading: "불러오는 중이에요"
    case .failed: "불러오지 못했어요. 눌러서 다시 시도"
    case .loaded: items.isEmpty ? "오늘 고른 활동이 없어요" : "시리즈 \(total)개 중 \(seen)개 봤어요"
    }
  }

  /// 끝 화면의 제목: 더 받아도 그대로였거나 오늘 고른 활동이 없으면 "오늘 더 고를 활동이 없어요"
  var endTitle: String {
    isExhausted || items.isEmpty ? "오늘 더 고를 활동이 없어요" : "오늘 대기열을 다 봤어요"
  }

  /// 본 것으로 세지 않은 첫 카드(이어 보기의 시작)
  private var firstUnseen: QueueItem? { items.first { !$0.seen } }

  // MARK: 받기

  /// 처음이거나 실패했거나 계정이 바뀌었거나 5분이 지났을 때만 받는다
  func loadIfNeeded(using session: SessionStore) async {
    switch status {
    case .loading: return
    case .idle, .failed: break
    case .loaded:
      let isStale = loadedAt.map { Date.now.timeIntervalSince($0) > 300 } ?? true
      guard isStale || loadedFor != session.userID else { return }
    }
    await load(using: session)
  }

  /// 오늘 묶음을 다시 받는다. 열려 있는 동안에는 카드 순서가 흔들리지 않게 보이던 것을 그대로 두고 받지 못하면 조용히 넘어간다
  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    if items.isEmpty { status = .loading }
    do {
      let bundle = try await fetchBundle(using: session)
      guard started == generation else { return }
      adopt(bundle)
      loadedFor = session.userID
      loadedAt = .now
      status = .loaded
      failureMessage = nil
    } catch {
      guard started == generation else { return }
      if items.isEmpty {
        status = .failed
        failureMessage = LoadFailure.message(for: error, subject: "맞춤 대기열")
      }
    }
  }

  /// 계정이 바뀌었거나 로그아웃했을 때: 받은 것과 보던 자리를 모두 비운다(열려 있던 커버도 닫힌다)
  func reset() {
    generation += 1
    outbox?.cancel()
    outbox = nil
    status = .idle
    failureMessage = nil
    items = []
    isPersonalized = true
    isOpen = false
    showsIntro = false
    entered = false
    isSheetOpen = false
    position = nil
    committed = nil
    isRefilling = false
    refillFailed = false
    isExhausted = false
    reactedOnLeave = []
    otherReactions = []
    busyToggles = []
    pendingRemoval = nil
    loadedFor = nil
    loadedAt = nil
    #if DEBUG
      fixtureRefills = 0
    #endif
  }

  private func adopt(_ bundle: QueueBundle) {
    items = bundle.items
    isPersonalized = bundle.personalized
    // 받는 사이 사라진 자리를 가리키지 않게 한다
    if let position, position != Self.endID, !items.contains(where: { $0.id == position }) {
      let start = firstUnseen?.id ?? Self.endID
      self.position = start
      committed = start
    }
  }

  private func fetchBundle(
    refill: Bool = false, using session: SessionStore
  ) async throws -> QueueBundle {
    #if DEBUG
      if DebugFixtures.isOn { return try fixtureBundle(refill: refill) }
    #endif
    let request = APIRequest(
      method: refill ? .post : .get,
      path: refill ? "/v1/discover/queue/refill" : "/v1/discover/queue",
      query: [URLQueryItem(name: "size", value: String(Self.size))])
    // 기다리는 화면이 취소돼도 요청은 끝까지 간다
    return try await Task { try await session.send(request, as: QueueBundle.self) }.value
  }

  // MARK: 열기와 닫기

  /// 진입 카드를 눌렀을 때: 반응하지 않은 첫 카드부터 연다. 남은 카드가 없으면(오늘 묶음이 비었어도) 끝 화면,
  /// 오늘 아직 아무 반응도 없고 이번에 처음 들어오면 진입 화면이다
  func open(closeTitle: String = "홈으로") {
    self.closeTitle = closeTitle
    isSheetOpen = false
    let start = firstUnseen
    position = start?.id ?? Self.endID
    committed = position
    showsIntro = start != nil && !entered && seen == 0
    shownAt = .now
    isOpen = true
  }

  /// 닫는다. 본 수와 지금 카드는 남는다
  func close() {
    isOpen = false
    isSheetOpen = false
    // 넘기다 닫았다 다시 열어도 그 카드가 그대로 있게, 빼기로 한 카드는 지금 뺀다
    applyPendingRemoval()
  }

  /// 진입 화면의 "첫 카드 보기"
  func startCards() {
    showsIntro = false
    entered = true
    shownAt = .now
  }

  // MARK: 넘기기

  /// `id` 다음 쪽(마지막 카드면 끝 화면). 같은 시리즈를 함께 빼는 중이면 그 카드들은 건너뛴다
  func nextID(after id: String, skippingProgram programID: String? = nil) -> String {
    guard let index = items.firstIndex(where: { $0.id == id }) else { return Self.endID }
    let rest = items[(index + 1)...]
    return rest.first { programID == nil || $0.program.id != programID }?.id ?? Self.endID
  }

  /// 넘김이 멈췄을 때(스크롤이 쉬거나 움직임 없이 옮겼을 때) 부른다. 앞으로 넘어갔으면 떠난 카드에 반응을 남기고, 빼기로 한 카드를 뺀다
  func settle(using session: SessionStore) {
    if let target = position, let old = committed, target != old {
      committed = target
      let oldIndex = pageIndex(of: old)
      let newIndex = pageIndex(of: target)
      if let oldIndex, let newIndex, newIndex > oldIndex,
        let item = items.first(where: { $0.id == old }),
        !reactedOnLeave.contains(old)
      {
        let early = Date.now.timeIntervalSince(shownAt) < Self.earlySkipWithin
        react(early ? .skipEarly : .complete, to: item, using: session)
      }
      reactedOnLeave.remove(old)
      shownAt = .now
    }
    applyPendingRemoval()
  }

  private func pageIndex(of id: String) -> Int? {
    id == Self.endID ? items.count : items.firstIndex { $0.id == id }
  }

  // MARK: 반응

  /// 반응 하나를 남긴다(받아 둔 묶음을 바로 고치고 서버에 보낸다. 서버에는 대표 활동 id로 보낸다). 카드를 떠나며 하는 반응이면 돌려주는 값이 다음에 갈 쪽이고,
  /// 카드를 빼는 반응은 날아간 뒤(`settle`)에 뺀다
  @discardableResult
  func react(
    _ signal: QueueSignal, to item: QueueItem, tag: ProgramTag? = nil, leaving: Bool = false,
    using session: SessionStore
  ) -> String? {
    if signal.countsAsSeen { mark(item.id) { $0.seen = true } }
    if signal != .bookmark, signal.countsAsSeen { otherReactions.insert(item.id) }
    if signal == .bookmark {
      mark(item.id) { $0.bookmarked = true }
      // 찜은 카드를 넘기지 않는다. 나중에 이 카드를 떠날 때 `SKIP_EARLY` · `COMPLETE`가 찜 뒤에 더 나가지 않게 한다
      reactedOnLeave.insert(item.id)
    }
    // 관심 없어요는 찜을 지운다(서버도 같다)
    if signal == .dismiss { mark(item.id) { $0.bookmarked = false } }
    var target: String?
    if leaving {
      reactedOnLeave.insert(item.id)
      let hidesProgram = signal == .hideProgram
      target = nextID(after: item.id, skippingProgram: hidesProgram ? item.program.id : nil)
      if signal.removesCard(of: item) {
        pendingRemoval = (item.id, hidesProgram ? item.program.id : nil)
      }
    }
    post(signal, activityID: item.activity.id, tagID: tag?.id, using: session) { [weak self] in
      guard let self else { return }
      if signal == .bookmark {
        mark(item.id) { $0.bookmarked = false }
        toast = .failure("찜하지 못했어요")
      } else if signal.removesCard(of: item) {
        // 서버 묶음으로 되돌린다(뺀 카드가 서버에는 남아 있다)
        Task { await self.load(using: session) }
      }
    }
    if signal == .ineligible, !signal.removesCard(of: item) {
      // 시리즈에 다른 후보가 있으면 카드는 다음 대표로 남는다: 신호가 간 뒤 서버 묶음을 다시 받아 대표를 바꾼다
      Task {
        await outbox?.value
        await load(using: session)
      }
    }
    return target
  }

  /// 찜을 취소한다(`DELETE /v1/bookmarks/{activityId}`, 넘기지 않는다). 다른 반응이 없으면 본 수에서도 빠진다
  func unbookmark(_ item: QueueItem, using session: SessionStore) {
    let keepsSeen = otherReactions.contains(item.id)
    mark(item.id) {
      $0.bookmarked = false
      $0.seen = keepsSeen
    }
    send(
      APIRequest(method: .delete, path: "/v1/bookmarks/\(item.activity.id)"),
      using: session
    ) { [weak self] in
      self?.mark(item.id) {
        $0.bookmarked = true
        $0.seen = true
      }
      self?.toast = .failure("찜을 취소하지 못했어요")
    }
  }

  /// 모집 예정 카드의 "열리면 알림"을 걸거나 푼다(`PUT` · `DELETE /v1/recruitment-alerts/{activityId}`). 먼저 바꿔 보이고 실패하면 되돌린다
  func toggleRecruitmentAlert(_ item: QueueItem, using session: SessionStore) {
    let key = Self.alertKey(item)
    guard !busyToggles.contains(key) else { return }
    let turnsOn = !item.recruitmentAlert
    mark(item.id) { $0.recruitmentAlert = turnsOn }
    busyToggles.insert(key)
    Task {
      defer { busyToggles.remove(key) }
      #if DEBUG
        if DebugFixtures.isOn {
          NSLog("[queue-signal] alert %@ %@", turnsOn ? "PUT" : "DELETE", item.activity.id)
          return
        }
      #endif
      do {
        try await RecruitmentAlert.set(turnsOn, activityID: item.activity.id, using: session)
        // 알림이 필요한 동작 직후라 이때 기기 알림 권한을 처음 묻는다
        if turnsOn { await PushCenter.shared.requestAuthorizationIfNeeded() }
      } catch {
        mark(item.id) { $0.recruitmentAlert = !turnsOn }
        if case SessionError.signedOut = error { return }
        toast = .failure(RecruitmentAlert.failureMessage(for: error))
      }
    }
  }

  /// 모집 마감 · 끝난 카드의 "시리즈 팔로우"를 걸거나 푼다(`PUT` · `DELETE /v1/program-follows/{programId}`). 먼저 바꿔 보이고 실패하면 되돌린다
  func toggleProgramFollow(_ item: QueueItem, using session: SessionStore) {
    let key = Self.followKey(item)
    guard !busyToggles.contains(key) else { return }
    let programID = item.program.id
    let target = FollowTarget.program(programID)
    let turnsOn = !item.programFollowed
    setProgramFollowed(turnsOn, programID: programID)
    busyToggles.insert(key)
    Task {
      defer { busyToggles.remove(key) }
      #if DEBUG
        if DebugFixtures.isOn {
          NSLog("[queue-signal] follow %@ %@", turnsOn ? "PUT" : "DELETE", programID)
          return
        }
      #endif
      do {
        try await session.send(APIRequest(method: turnsOn ? .put : .delete, path: target.path))
      } catch {
        setProgramFollowed(!turnsOn, programID: programID)
        if case SessionError.signedOut = error { return }
        toast = .failure(
          FollowLabels.failureMessage(for: error, target: target, cancelling: !turnsOn))
      }
    }
  }

  private func setProgramFollowed(_ followed: Bool, programID: String) {
    for index in items.indices where items[index].program.id == programID {
      items[index].programFollowed = followed
    }
  }

  static func alertKey(_ item: QueueItem) -> String { "alert:\(item.activity.id)" }
  static func followKey(_ item: QueueItem) -> String { "follow:\(item.program.id)" }

  /// 카드나 ⓘ를 눌렀다: 시리즈(프로그램) 화면을 연다
  func openDetail(using session: SessionStore) {
    guard let item = current, !isSheetOpen else { return }
    react(.openDetail, to: item, using: session)
    isSheetOpen = true
  }

  private func post(
    _ signal: QueueSignal, activityID: String, tagID: String?, using session: SessionStore,
    onFailure: @escaping () -> Void
  ) {
    // 찜은 신호가 아니라 찜 API다(서버가 추천에 찜을 관심으로 반영한다)
    let request =
      signal == .bookmark
      ? APIRequest(method: .put, path: "/v1/bookmarks/\(activityID)")
      : APIRequest(
        method: .post, path: "/v1/me/recommendation-signals",
        body: QueueSignalBody(activityId: activityID, kind: signal.rawValue, tagId: tagID))
    send(request, using: session, onFailure: onFailure)
  }

  private func send(
    _ request: APIRequest, using session: SessionStore, onFailure: @escaping () -> Void
  ) {
    #if DEBUG
      if DebugFixtures.isOn {
        // 보낼 곳이 없는 대신 무엇을 보냈을 법한지 남긴다(`xcrun simctl spawn <기기> log show`로 본다)
        if let body = request.body as? QueueSignalBody {
          NSLog("[queue-signal] POST %@ %@ %@", body.kind, body.activityId, body.tagId ?? "-")
        } else {
          NSLog(
            "[queue-signal] %@ %@", request.method.rawValue,
            request.query.map { "\($0.name)=\($0.value ?? "")" }.joined(separator: "&"))
        }
        if DebugFixtures.value("QUEUEFAIL") != nil { onFailure() }
        return
      }
    #endif
    let previous = outbox
    outbox = Task {
      await previous?.value
      guard !Task.isCancelled else { return }
      do {
        try await session.send(request)
      } catch {
        // 로그아웃으로 끊긴 요청은 알리지 않는다
        if case SessionError.signedOut = error { return }
        onFailure()
      }
    }
  }

  private func mark(_ id: String, _ change: (inout QueueItem) -> Void) {
    guard let index = items.firstIndex(where: { $0.id == id }) else { return }
    change(&items[index])
  }

  private func applyPendingRemoval() {
    guard let removal = pendingRemoval, committed != removal.id else { return }
    pendingRemoval = nil
    items.removeAll {
      $0.id == removal.id || (removal.programID != nil && $0.program.id == removal.programID)
    }
  }

  // MARK: 다음 묶음

  /// 끝 화면의 "더 받기"(`POST /v1/discover/queue/refill`): 몇 번이든 받을 수 있다. 묶음 전체가 돌아오고,
  /// 본 것으로 세지 않은 카드가 있으면 그 첫 카드로 간다. 하나도 없으면(모든 후보를 뺐다) 끝 화면이 "오늘 더 고를 활동이 없어요"가 된다
  func refill(using session: SessionStore) async {
    guard !isRefilling else { return }
    isRefilling = true
    refillFailed = false
    defer { isRefilling = false }
    await outbox?.value
    do {
      let bundle = try await fetchBundle(refill: true, using: session)
      items = bundle.items
      isPersonalized = bundle.personalized
      loadedFor = session.userID
      loadedAt = .now
      status = .loaded
      pendingRemoval = nil
      if let start = firstUnseen {
        isExhausted = false
        entered = true
        showsIntro = false
        position = start.id
        committed = start.id
        shownAt = .now
      } else {
        isExhausted = true
        position = Self.endID
        committed = Self.endID
      }
    } catch {
      refillFailed = true
    }
  }
}
