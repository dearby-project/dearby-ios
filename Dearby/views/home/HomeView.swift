import SwiftUI

/// 홈 탭의 루트(시안 ① ②): 큰 제목 `홈` 아래 "내 활동"(로그인 필요, 서버 상태 순), "지원할 수 있는 활동"(마감이 가까운 순),
/// "모집 예정인 활동"(시작이 가까운 순) 세 묶음을 이 순서로 늘 제목과 함께 보인다. 공개 두 목록은 로그인 없이 병렬로 받고
/// 날짜 소제목(마감일 · 시작일, 서울 날짜)으로 묶는다. 목록 끝에서 다음 쪽을 이어 받고 아래로 당겨 셋을 다시 받는다.
/// 공개 목록의 행을 누르면 활동 상세로 줌 전환으로 간다(내 활동 행은 같은 활동이 공개 목록에도 있을 수 있어 기본 push).
///
/// 비는 경우: 묶음마다 한 줄 빈 표시를 둔다(전체 빈 상태는 없다). 로그아웃 상태의 내 활동도 같은 빈 표시이고 로그인 안내는 맞춤 대기열 카드가 맡는다(시안 ②).
/// 실패는 그 묶음 자리에 다시 시도 줄을, 불러오는 중은 자리 표시 행을 둔다.
/// 맞춤 대기열 카드(시안 ① ②)가 이 목록의 첫 줄이다
struct HomeView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openQRExchange) private var openQRExchange
  @Environment(MyProfileStore.self) private var profile
  /// 지금 모집 중인 줄(프로그램마다 대표 회차 하나). 홈은 처음 다섯 줄만 받고 나머지는 "모두 보기"의 전체 목록이 받는다
  @State private var open = DiscoverFeedStore(recruitmentStatus: .open, pageSize: Self.openPreview)
  @State private var upcoming = ActivityFeedStore(recruitmentStatus: .upcoming)
  @State private var mine = MyActivitiesStore()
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
        .dearbyToast($toast)
        // 로그인 · 로그아웃 · 계정 바뀜에 맞춰, 그리고 상세에서 참여 · 취소하고 돌아올 때마다 다시 받는다
        // (보이던 목록은 받는 동안 그대로 둔다). 스택 안쪽에 붙어 있어야 홈이 다시 보일 때 돈다
        .task(id: session.userID) { await mine.load(using: session) }
        // 계정이 바뀌면 대기열을 처음 상태로 돌린다(열려 있던 커버도 닫힌다)
        .onChange(of: session.userID) { queue = MatchQueueModel() }
    }
    .task { await loadIfNeeded() }
  }

  private static let myIcon = "person.crop.rectangle.stack"
  /// 홈의 "지원할 수 있는 활동"이 보여 주는 줄 수
  private static let openPreview = 5

  // MARK: 상태

  /// 모집 예정에서 이미 지원할 수 있는 활동은 뺀다(두 목록을 따로 받는 사이 시작 분이 지나면 양쪽에 들 수 있다)
  private var upcomingItems: [ActivitySummary] {
    let openIDs = Set(open.lines.map(\.id))
    return upcoming.items.filter { !openIDs.contains($0.id) }
  }

  /// 빠른 단추(계약 02 "홈의 오늘과 내 활동", 홈의 맨 위): `QR 교환`은 로그인했고 프로필이 있으면 언제나 보이고 누르면 명함 탭의 내 QR로 간다.
  /// `오늘 시간표`는 시간표가 생기면 이 줄 앞에 더한다
  @ViewBuilder
  private var quickButtons: some View {
    if session.userID != nil, profile.status.isLoaded {
      Section {
        Button {
          openQRExchange()
        } label: {
          // `Label`은 목록 줄 안에서 아이콘과 글 사이가 넓게 벌어진다
          HStack(spacing: 6) {
            Image(systemName: "qrcode").accessibilityHidden(true)
            Text("QR 교환")
          }
        }
        .buttonStyle(.dearby(.mint, size: .small))
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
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
    let today = CalendarDay.today()
    return List {
      Group {
        quickButtons
        // 맞춤 대기열의 제자리는 발견 맨 위다. 홈에는 내 활동이 하나도 없을 때만 함께 보인다(로그아웃 상태의 로그인 안내 포함)
        if session.userID == nil || (mine.status == .loaded && mine.items.isEmpty) {
          queueEntry
        }
        mySections
        openSections(today: today)
        feedSections(
          title: "모집 예정인 활동", sub: "시작이 가까운 순", empty: "아직 모집 예정인 활동이 없어요",
          icon: "calendar.badge.clock",
          store: upcoming, items: upcomingItems, today: today)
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

  @ViewBuilder
  private func feedSections(
    title: String, sub: String, empty: String, icon: String, store: ActivityFeedStore,
    items: [ActivitySummary], today: CalendarDay
  ) -> some View {
    switch store.status {
    case .loaded where items.isEmpty:
      DearbySectionTitleRow(title: title, sub: sub)
      Section { DearbyEmptyLine(text: empty, systemImage: icon) }
    case .loaded:
      DearbySectionTitleRow(title: title, sub: sub)
      ForEach(ActivityLabels.groupByDay(items, status: store.recruitmentStatus ?? .open)) { group in
        Section {
          ForEach(group.items) { activity in
            row(activity, isLast: activity.id == items.last?.id, in: store)
          }
        } header: {
          if let day = group.day { DearbyDayHeader(day: day, today: today) }
        }
      }
      DearbyMoreFooter(state: store.moreState, centered: true) {
        Task { await store.retryLoadMore(using: session) }
      }
    case .failed:
      DearbySectionTitleRow(title: title, sub: sub)
      Section {
        DearbyFailureRow(message: store.failureMessage ?? "", centered: true) {
          Task { await store.refresh(using: session) }
        }
      }
    case .idle, .loading:
      DearbySectionTitleRow(title: title, sub: sub)
      Section {
        ForEach(0..<3, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
        }
      }
    }
  }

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
            row(activity, isLast: false, in: nil)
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

  private func row(_ activity: ActivitySummary, isLast: Bool, in store: ActivityFeedStore?)
    -> some View
  {
    NavigationLink(value: ActivityDestination(activity, zooms: true)) {
      ActivityRow(activity: activity)
        .matchedTransitionSource(id: activity.id, in: zoomSource)
    }
    .listRowInsets(.dearbyRow)
    .onAppear {
      if isLast, let store {
        Task { await store.loadMore(using: session) }
      }
    }
  }

  // MARK: 불러오기

  private func loadIfNeeded() async {
    async let first: Void = open.loadIfNeeded(using: session)
    async let second: Void = upcoming.loadIfNeeded(using: session)
    _ = await (first, second)
  }

  /// 세 목록을 병렬로 다시 받는다. 보이는 목록이 있는데 실패했으면 토스트로 알린다
  private func refreshAll() async {
    // 보이던 목록이 있었는데 실패한 쪽만 토스트로 알린다(없던 쪽은 그 자리의 다시 시도 줄이 말한다)
    let hadOpen = !open.lines.isEmpty
    let hadUpcoming = !upcoming.items.isEmpty
    let hadMine = !mine.items.isEmpty
    async let first = open.refresh(using: session)
    async let second = upcoming.refresh(using: session)
    async let third = mine.load(using: session)
    let (openSucceeded, upcomingSucceeded, mineSucceeded) = await (first, second, third)
    if (!openSucceeded && hadOpen) || (!upcomingSucceeded && hadUpcoming)
      || (!mineSucceeded && hadMine)
    {
      toast = ToastMessage("새로 고치지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }
}

#Preview {
  let session = SessionStore()
  HomeView()
    .environment(session)
    .environment(MyProfileStore(session: session))
}
