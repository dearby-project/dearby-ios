import SwiftUI

/// 홈 탭의 루트(시안 14 "홈의 내 활동", 계약 02 "홈의 오늘과 내 활동" · "앱의 Live 카드"): 큰 제목 `홈` 아래 Live 카드(잠금 화면에 띄워 둔 활동만) · 빠른 단추 `오늘 시간표` · `내 활동 ›`(참여 이력으로) ·
/// 지원 중(선발 중, 발표가 가까운 순) · 참가 중 카드(활동마다 그림자 카드), 이어서 "지원할 수 있는 활동"(계약의 "지금 모집 중": 마감이 가까운 순 다섯 줄과 모두 보기) 묶음이다.
/// 맞춤 대기열 카드는 로그아웃 상태(로그인 안내)이거나 오늘 · 지원 중 · 참가 중이 모두 비었을 때만 보인다.
/// 모집 예정인 활동은 발견 탭의 "곧 모집해요"에 있다. 지원할 수 있는 활동은 웹 홈처럼 마감 날짜 소제목(서울 날짜)으로 묶고 줄에는 마감 시각을 쓴다(`모집 17:00 마감`). 아래로 당겨 둘을 다시 받는다.
/// 공개 목록의 행을 누르면 활동 상세로 줌 전환으로 간다(내 활동 행은 같은 활동이 공개 목록에도 있을 수 있어 기본 push).
///
/// 비는 경우: 묶음마다 한 줄 빈 표시를 둔다(전체 빈 상태는 없다). 로그아웃 상태의 내 활동도 같은 빈 표시이고 로그인 안내는 맞춤 대기열 카드가 맡는다(시안 ②).
/// 실패는 그 묶음 자리에 다시 시도 줄을, 불러오는 중은 자리 표시 행을 둔다.
/// 맞춤 대기열 카드(시안 ① ②)는 내 활동이 하나도 없을 때만 이 목록 위쪽에 보인다(제자리는 발견 맨 위)
struct HomeView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.scenePhase) private var scenePhase
  @Environment(NotificationsStore.self) private var notifications
  @State private var push = PushCenter.shared
  /// 지금 모집 중인 줄(프로그램마다 대표 회차 하나). 홈은 처음 다섯 줄만 받고 나머지는 "모두 보기"의 전체 목록이 받는다
  @State private var open = DiscoverFeedStore(recruitmentStatus: .open, pageSize: Self.openPreview)
  @State private var mine = MyActivitiesStore()
  /// 선발 결과 묻기(`통과` · `탈락` · `아직 몰라요`)에 답하는 모델
  @State private var answers = StageAnswerModel()
  /// 참가 중 카드의 과제 줄("3주차 과제 4개 중 1개를 냈어요")
  @State private var tasks = MyActivityTasksStore()
  /// 오늘의 변경: 오늘 걸친 쉬는 날 · 오늘 취소된 회차(계약 02 "Live 카드")
  @State private var todayChanges = TodayChangesStore()
  /// 오늘 걸친 내 시간표 칸(없으면 오늘 카드와 "오늘 시간표" 단추가 없다). 앱에 하나이고 잠금 화면의 진행 중 표시와 함께 쓴다
  @Environment(TodayTimetableStore.self) private var today
  @State private var showsMyTimetable = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// 지금 잠금 화면에 띄워 둔 활동(카드로 올라가는 활동). 켜고 끄는 대로 바뀐다
  private let live = TodayLiveActivityController.shared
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
          await loadTasks()
          await loadTodayChanges()
        }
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
    Section {
      QueueEntryCard()
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
    }
  }

  private var content: some View {
    List {
      Group {
        if session.userID == nil {
          // 로그인 안내는 대기열 카드가 맡는다(시안 ②)
          queueEntry
          mySignedOut
        } else {
          signedInSections
        }
        openSections(today: CalendarDay.today())
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .refreshable { await refreshAll() }
    // 켜면 카드가 맨 위로 올라오고 끄면 내 활동 줄로 돌아가는 사이는 기본 전환이고, 동작 줄이기면 바로 바뀐다
    .animation(reduceMotion ? nil : .default, value: liveCards.map(\.id))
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

  // MARK: 내 활동(시안 14)

  /// 홈 맨 위 Live 카드(계약 02 "Live 카드"): 지금 잠금 화면에 떠 있는 활동만, 개수 제한 없이 쌓는다. 줄의 `shownIDs`와 같아 어느 쪽 토글로 꺼도 함께 꺼진다
  private var liveCards: [TodayLiveCards.Card] {
    guard session.userID != nil else { return [] }
    return TodayLiveCards.cards(
      todayCards: today.cards, shownIDs: live.isEnabled ? live.shownIDs : [])
  }

  /// 지원 중 · 참가 중 카드 목록(Live 카드에 오른 활동도 그대로 둔다). 다섯 장까지 보인다
  private var applying: [MyActivity] { Array(MyActivityCardLabels.applying(mine.items).prefix(5)) }
  private var participatingRows: [MyActivity] {
    Array(MyActivityCardLabels.participating(mine.items).prefix(5))
  }

  /// 활동의 오늘 카드(오늘 일정이 있는 활동의 줄에 오늘 시각 줄과 `LIVE` 토글을 붙인다). 끝나지 않은 것을 먼저 고른다
  private func todayCard(for activityID: String) -> TodayTimetableCard? {
    let cards = today.cards.filter { $0.block.activityId == activityID && !$0.block.cancelled }
    return cards.first { $0.state != "ENDED" } ?? cards.first
  }

  /// 로그아웃: 빈 표시(로그인 안내는 맞춤 대기열 카드가 맡는다)
  @ViewBuilder
  private var mySignedOut: some View {
    DearbySectionTitleRow(title: "내 활동")
    Section { DearbyEmptyLine(text: "아직 참여 중인 활동이 없어요", systemImage: Self.myIcon) }
  }

  /// 로그인: 오늘 → 대기열 카드(모두 비었을 때만) → `내 활동 ›` → 지원 중 → 참가 중. 서버가 준 순서(상태 순)가 아니라 카드마다 다음 일정 순으로 다시 정렬한다
  @ViewBuilder
  private var signedInSections: some View {
    let title = "내 활동"
    let liveCards = liveCards
    let calendarToday = CalendarDay.today()
    let rows = (applying + participatingRows).sorted {
      (MyActivityCardLabels.nextInstant($0) ?? .distantFuture)
        < (MyActivityCardLabels.nextInstant($1) ?? .distantFuture)
    }
    let groups = MyActivityLabels.groupByNextDay(rows) { item in
      MyActivityLabels.nextDay(
        item, today: calendarToday,
        hasTodayCard: item.status != .selecting && todayCard(for: item.activityId) != nil)
    }
    let hasCards = !liveCards.isEmpty || !rows.isEmpty
    // 맨 위: Live 카드(켜진 활동만, 없으면 자리 없음) → 빠른 단추(오늘 일정이 있는 날만)
    if !liveCards.isEmpty {
      TodayLiveCardsSection(cards: liveCards)
    }
    if !today.cards.isEmpty {
      TodayQuickButton(
        isLive: today.cards.contains(where: \.isLive), openMyTimetable: { showsMyTimetable = true })
    }
    // Live 카드 아래, 내 활동 줄 위: 오늘의 변경(둘 다 없으면 자리 없음, Live 카드가 없어도 보인다)
    TodayChangesSection(holidays: todayChanges.holidays, cancelled: todayChanges.cancelled)
    // 맞춤 대기열의 제자리는 발견 맨 위다. 홈에는 오늘 · 지원 중 · 참가 중이 모두 비었을 때만 함께 보인다
    if mine.status == .loaded && today.isLoaded(for: session.userID) && !hasCards {
      queueEntry
    }
    DearbySectionLinkRow(title: title, value: MyActivityHistoryDestination())
    switch mine.status {
    case .loaded:
      if !hasCards {
        Section { DearbyEmptyLine(text: "아직 참여 중인 활동이 없어요", systemImage: Self.myIcon) }
      }
      // 줄마다의 다음 날짜로 묶고 날짜 소제목을 둔다(계약 02 "내 활동 줄의 날짜 묶음"). 지원 중 · 참가 중은 줄의 상태 글리프로 가른다
      ForEach(groups) { group in
        Section {
          ForEach(group.items) { item in
            if item.status == .selecting {
              MyActivityLinkRow(
                item: item, answers: answers, onAnswered: { mine.replace($0) },
                onFailure: { toast = $0 }
              )
              .listRowInsets(.dearbyRow)
            } else {
              MyActivityLinkRow(
                item: item, tasks: tasks.tasks[item.activityId],
                today: todayCard(for: item.activityId), answers: answers,
                onAnswered: { mine.replace($0) }, onFailure: { toast = $0 }
              )
              .listRowInsets(.dearbyRow)
            }
          }
        } header: {
          DearbyDayHeader(title: MyActivityLabels.dayHeading(group.day, today: calendarToday))
        }
      }
    case .failed:
      Section {
        DearbyFailureRow(message: mine.failureMessage ?? "", centered: true) {
          Task {
            await mine.load(using: session)
            await loadTasks()
          }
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

  /// 참가 중 카드(다섯 장까지)의 과제 줄을 받는다. 실패해도 카드는 다음 일정 줄로 그려진다
  private func loadTodayChanges() async {
    await todayChanges.load(activities: mine.items, using: session)
  }

  private func loadTasks() async {
    guard session.userID != nil else { return tasks.reset() }
    await tasks.load(activityIDs: participatingRows.map(\.activityId), using: session)
  }

  private func row(_ activity: ActivitySummary) -> some View {
    NavigationLink(value: ActivityDestination(activity, zooms: true)) {
      ActivityRow(activity: activity)
        .matchedTransitionSource(id: activity.id, in: zoomSource)
    }
    .listRowInsets(.dearbyRow)
  }

  // MARK: 불러오기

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
    await loadTasks()
    await loadTodayChanges()
    if (!openSucceeded && hadOpen) || (!mineSucceeded && hadMine) {
      toast = .failure("새로 고치지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }
}

#Preview {
  let session = SessionStore()
  HomeView()
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(NotificationsStore())
    .environment(TodayTimetableStore())
}
