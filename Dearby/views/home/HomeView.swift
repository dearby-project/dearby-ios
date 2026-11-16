import SwiftUI

/// 홈 탭의 루트(시안 ① ②, 계약 02 "홈의 오늘과 내 활동"): 큰 제목 `홈` 아래 "내 활동"(로그인 필요, 서버 상태 순),
/// "지원할 수 있는 활동"(계약의 "지금 모집 중": 마감이 가까운 순 다섯 줄과 모두 보기) 묶음을 이 순서로 늘 제목과 함께 보인다.
/// 모집 예정인 활동은 발견 탭의 "곧 모집해요"에 있다. 지원할 수 있는 활동은 웹 홈처럼 마감 날짜 소제목(서울 날짜)으로 묶고 줄에는 마감 시각을 쓴다(`모집 17:00 마감`). 아래로 당겨 둘을 다시 받는다.
/// 공개 목록의 행을 누르면 활동 상세로 줌 전환으로 간다(내 활동 행은 같은 활동이 공개 목록에도 있을 수 있어 기본 push).
///
/// 비는 경우: 묶음마다 한 줄 빈 표시를 둔다(전체 빈 상태는 없다). 로그아웃 상태의 내 활동도 같은 빈 표시이고 로그인 안내는 맞춤 대기열 카드가 맡는다(시안 ②).
/// 실패는 그 묶음 자리에 다시 시도 줄을, 불러오는 중은 자리 표시 행을 둔다.
/// 맞춤 대기열 카드(시안 ① ②)는 내 활동이 하나도 없을 때만 이 목록 위쪽에 보인다(제자리는 발견 맨 위)
struct HomeView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openLogin) private var openLogin
  @Environment(\.scenePhase) private var scenePhase
  @Environment(NotificationsStore.self) private var notifications
  @State private var push = PushCenter.shared
  /// 지금 모집 중인 줄(프로그램마다 대표 회차 하나). 홈은 처음 다섯 줄만 받고 나머지는 "모두 보기"의 전체 목록이 받는다
  @State private var open = DiscoverFeedStore(recruitmentStatus: .open, pageSize: Self.openPreview)
  @State private var mine = MyActivitiesStore()
  /// 오늘 걸친 내 시간표 칸(없으면 오늘 카드와 "오늘 시간표" 단추가 없다)
  @State private var today = TodayTimetableStore()
  /// 오늘의 바뀐 일정 · 취소된 일정 · 쉬는 날
  @State private var changes = ScheduleChangesStore()
  @State private var showsMyTimetable = false
  @State private var queue = MatchQueueModel()
  @State private var toast: ToastMessage?
  @Namespace private var zoomSource

  var body: some View {
    NavigationStack {
      content
        .background(Color(.screenBackground))
        .dearbyLeadingTitle("홈")
        .dearbyDetailDestinations(zoomSource: zoomSource)
        .navigationDestination(for: MyActivityHistoryDestination.self) { _ in
          MyActivityHistoryView()
        }
        .navigationDestination(for: OpenActivitiesDestination.self) { _ in
          OpenActivitiesView()
        }
        .navigationDestination(for: NotificationsDestination.self) { _ in
          NotificationsView()
        }
        .toolbar { bell }
        .navigationDestination(isPresented: $showsMyTimetable) { MyTimetableView() }
        .dearbyToast($toast)
        // 로그인 · 로그아웃 · 계정 바뀜에 맞춰, 그리고 상세에서 참여 · 취소하고 돌아올 때마다 다시 받는다
        // (보이던 목록은 받는 동안 그대로 둔다). 스택 안쪽에 붙어 있어야 홈이 다시 보일 때 돈다
        .task(id: session.userID) {
          async let todayCards: Void = today.load(using: session)
          await mine.load(using: session)
          await todayCards
          await loadChanges()
        }
        // 계정이 바뀌면 대기열을 처음 상태로 돌린다(열려 있던 커버도 닫힌다)
        .onChange(of: session.userID) { queue = MatchQueueModel() }
        // 종 배지: 홈이 보일 때, 앱이 앞으로 올 때, 앱이 앞에 있는 동안 알림이 올 때 다시 센다
        .task(id: session.userID) { await notifications.refreshUnreadCount(using: session) }
        .onChange(of: push.receivedCount) {
          Task { await notifications.refreshUnreadCount(using: session) }
        }
        .onChange(of: scenePhase) { _, phase in
          if phase == .active { Task { await notifications.refreshUnreadCount(using: session) } }
        }
    }
    .task { await loadIfNeeded() }
  }

  private static let myIcon = "person.crop.rectangle.stack"
  /// 홈의 "지원할 수 있는 활동"이 보여 주는 줄 수
  private static let openPreview = 5

  // MARK: 상태

  /// 오른쪽 위 종(로그인했을 때만): 누르면 알림 목록, 안 읽은 알림이 있으면 수 배지
  @ToolbarContentBuilder
  private var bell: some ToolbarContent {
    if session.userID != nil {
      ToolbarItem(placement: .topBarTrailing) {
        NavigationLink(value: NotificationsDestination()) {
          Image(systemName: "bell")
        }
        .accessibilityLabel("알림")
        .accessibilityValue(
          notifications.unreadCount > 0 ? "안 읽은 알림 \(notifications.unreadCount)개" : ""
        )
        .badge(notifications.unreadCount)
      }
    }
  }

  /// 맞춤 대기열 카드(시안 ① ②). 로그아웃이면 로그인 안내이고 누르면 로그인 시트가 열린다
  private var queueEntry: some View {
    let signedIn = session.userID != nil
    return Section {
      QueueEntryCard(
        programs: queue.programs,
        subtitle: signedIn
          ? "프로그램 \(queue.total)개 중 \(queue.seen)개 봤어요" : "나에게 맞는 활동을 골라 드려요",
        isSignedIn: signedIn
      ) {
        if signedIn { queue.open() } else { openLogin() }
      }
      .listRowInsets(.dearbyRow)
      .listRowSeparator(.hidden)
    }
  }

  private var content: some View {
    List {
      Group {
        // 오늘(계약 02 "홈의 오늘과 내 활동"): 오늘 걸친 시간표 칸이 있을 때만 빠른 단추 `오늘 시간표`와 카드. QR 교환은 QR 탭이 맡는다
        let day = CalendarDay.today()
        let cancelled = changes.cancellations(on: day)
        let holidays = changes.holidays(on: day)
        if !today.cards.isEmpty || !cancelled.isEmpty || !holidays.isEmpty {
          TodayTimetableSection(
            cards: today.cards, changes: changes, cancelled: cancelled, holidays: holidays
          ) { showsMyTimetable = true }
        }
        // 맞춤 대기열의 제자리는 발견 맨 위다. 홈에는 내 활동이 하나도 없을 때만 함께 보인다(로그아웃 상태의 로그인 안내 포함)
        if session.userID == nil || (mine.status == .loaded && mine.items.isEmpty) {
          queueEntry
        }
        mySections
        openSections(today: CalendarDay.today())
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .refreshable { await refreshAll() }
    .fullScreenCover(
      isPresented: Binding(get: { queue.isOpen }, set: { if !$0 { queue.close() } })
    ) {
      MatchQueueView(model: queue)
    }
  }

  // MARK: 묶음

  /// 지원할 수 있는 활동(계약의 "지금 모집 중", `GET /v1/discover/activities?recruitmentStatus=OPEN&size=5`): 프로그램마다 대표 회차 한 줄을
  /// 마감이 가까운 순으로 다섯 줄까지 보이고, 더 있으면 "모두 보기"가 전체 목록 화면을 연다
  @ViewBuilder
  private func openSections(today: CalendarDay) -> some View {
    let title = "지원할 수 있는 활동"
    DearbySectionTitleRow(title: title, sub: "마감이 가까운 순")
    switch open.status {
    case .loaded where open.lines.isEmpty:
      Section { DearbyEmptyLine(text: "아직 모집 중인 활동이 없어요", systemImage: "tray") }
    case .loaded:
      ForEach(ActivityLabels.groupByDay(open.activities, status: .open)) { group in
        Section {
          ForEach(group.items) { activity in
            row(activity)
          }
        } header: {
          if let day = group.day { DearbyDayHeader(day: day, today: today) }
        }
      }
      if open.totalCount > open.lines.count {
        Section {
          NavigationLink(value: OpenActivitiesDestination()) {
            Text("모두 보기")
          }
          .navigationLinkIndicatorVisibility(.hidden)
          .buttonStyle(.dearby(.mint, size: .small))
          .frame(maxWidth: .infinity)
          .accessibilityLabel("\(title) 모두 보기")
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
        }
      }
    case .failed:
      Section {
        DearbyFailureRow(message: open.failureMessage ?? "", centered: true) {
          Task { await open.refresh(using: session) }
        }
      }
    case .idle, .loading:
      Section {
        ForEach(0..<3, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
        }
      }
    }
  }

  /// 내 활동: 로그아웃이면 빈 표시(로그인 안내는 맞춤 대기열 카드가 맡는다), 아니면 받은 상태대로이고 제목을 누르면 참여 이력(⑧-0)으로 간다. 서버가 정한 순서(참여 중 → 대기 중 → 선발 중 → 찜 → 끝남)를 그대로 쓴다
  @ViewBuilder
  private var mySections: some View {
    let title = "내 활동"
    if session.userID == nil {
      DearbySectionTitleRow(title: title)
      Section { DearbyEmptyLine(text: "아직 참여 중인 활동이 없어요", systemImage: Self.myIcon) }
    } else {
      switch mine.status {
      case .loaded where mine.items.isEmpty:
        DearbySectionLinkRow(title: title, value: MyActivityHistoryDestination())
        Section { DearbyEmptyLine(text: "아직 참여 중인 활동이 없어요", systemImage: Self.myIcon) }
      case .loaded:
        DearbySectionLinkRow(title: title, value: MyActivityHistoryDestination())
        Section {
          ForEach(mine.items) { item in
            NavigationLink(value: ActivityDestination(item.activity)) {
              MyActivityRow(item: item)
            }
            .listRowInsets(.dearbyRow)
          }
        }
      case .failed:
        DearbySectionLinkRow(title: title, value: MyActivityHistoryDestination())
        Section {
          DearbyFailureRow(message: mine.failureMessage ?? "", centered: true) {
            Task { await mine.load(using: session) }
          }
        }
      case .idle, .loading:
        DearbySectionLinkRow(title: title, value: MyActivityHistoryDestination())
        Section {
          ForEach(0..<3, id: \.self) { index in
            ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
          }
        }
      }
    }
  }

  private func row(_ activity: ActivitySummary) -> some View {
    NavigationLink(value: ActivityDestination(activity, zooms: true)) {
      ActivityRow(activity: activity)
        .matchedTransitionSource(id: activity.id, in: zoomSource)
    }
    .listRowInsets(.dearbyRow)
  }

  // MARK: 불러오기

  /// 오늘 카드의 활동과 확정된 참가자인 내 활동의 일정 · 쉬는 날(오늘 칸이 모두 취소돼 카드가 없는 날도 알리려고)
  private func loadChanges() async {
    guard session.userID != nil else {
      changes.reset()
      return
    }
    var sources = today.cards.map {
      ScheduleChangesStore.Source(activityID: $0.block.activityId, name: $0.block.activityName)
    }
    sources += mine.items.filter { $0.status == .participating || $0.status == .waiting }.map {
      ScheduleChangesStore.Source(activityID: $0.activityId, name: $0.activity.name)
    }
    #if DEBUG
      if DebugFixtures.isOn {
        sources.append(
          .init(activityID: DebugFixtures.bootcampActivityID, name: "개발 부트캠프 14기"))
      }
    #endif
    await changes.load(sources, using: session)
  }

  private func loadIfNeeded() async {
    await open.loadIfNeeded(using: session)
  }

  /// 두 목록을 병렬로 다시 받는다. 보이는 목록이 있는데 실패했으면 토스트로 알린다
  private func refreshAll() async {
    // 보이던 목록이 있었는데 실패한 쪽만 토스트로 알린다(없던 쪽은 그 자리의 다시 시도 줄이 말한다)
    let hadOpen = !open.lines.isEmpty
    let hadMine = !mine.items.isEmpty
    async let first = open.refresh(using: session)
    async let second = mine.load(using: session)
    async let third: Void = today.load(using: session)
    let (openSucceeded, mineSucceeded, _) = await (first, second, third)
    await loadChanges()
    if (!openSucceeded && hadOpen) || (!mineSucceeded && hadMine) {
      toast = ToastMessage("새로 고치지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }
}

#Preview {
  let session = SessionStore()
  HomeView()
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(NotificationsStore())
}
