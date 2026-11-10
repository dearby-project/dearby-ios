import SwiftUI

/// 홈 탭의 루트(시안 ① ②): 큰 제목 `홈` 아래 "지원할 수 있는 활동"(마감이 가까운 순)과 "모집 예정인 활동"(시작이 가까운 순).
/// 두 목록은 로그인 없이 병렬로 받고, 날짜 소제목(마감일 · 시작일, 서울 날짜)으로 묶는다. 목록 끝에서 다음 쪽을 이어 받고
/// 아래로 당겨 두 목록을 다시 받는다. 행을 누르면 활동 상세로 줌 전환으로 간다.
///
/// 비는 경우: 한쪽 목록이 비면 그 묶음을 그리지 않고(안내할 동작이 없다), 둘 다 비면 빈 상태 하나만 둔다.
/// 한쪽만 실패하면 그 묶음 자리에 다시 시도 줄을, 둘 다 실패하면 전체 오류를 둔다.
/// 맞춤 대기열 카드(#17)와 내 활동(서버 #104)은 이 목록 위에 붙는다(`List`의 첫 `Section`들)
struct HomeView: View {
  @Environment(SessionStore.self) private var session
  @State private var open = ActivityFeedStore(recruitmentStatus: .open)
  @State private var upcoming = ActivityFeedStore(recruitmentStatus: .upcoming)
  @State private var toast: ToastMessage?
  @Namespace private var zoomSource

  var body: some View {
    NavigationStack {
      content
        .background(Color(.screenBackground))
        .navigationTitle("홈")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(for: ActivityDestination.self) { destination in
          ActivityDetailView(destination: destination)
            .navigationTransition(.zoom(sourceID: destination.id, in: zoomSource))
        }
        .dearbyToast($toast)
    }
    .task { await loadIfNeeded() }
  }

  // MARK: 상태

  /// 모집 예정에서 이미 지원할 수 있는 활동은 뺀다(두 목록을 따로 받는 사이 시작 분이 지나면 양쪽에 들 수 있다)
  private var upcomingItems: [ActivitySummary] {
    let openIDs = Set(open.items.map(\.id))
    return upcoming.items.filter { !openIDs.contains($0.id) }
  }

  private var hasNoItems: Bool {
    open.status == .loaded && upcoming.status == .loaded && open.items.isEmpty
      && upcomingItems.isEmpty
  }

  @ViewBuilder
  private var content: some View {
    if open.status == .failed, upcoming.status == .failed {
      ContentUnavailableView {
        Label("활동을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
      } description: {
        Text(open.failureMessage ?? "")
      } actions: {
        Button("다시 시도") { Task { await refreshAll() } }
          .buttonStyle(.borderedProminent)
      }
    } else {
      feed
    }
  }

  private var feed: some View {
    let today = CalendarDay.today()
    return List {
      feedSections(
        title: "지원할 수 있는 활동", sub: "마감이 가까운 순", store: open, items: open.items, today: today)
      feedSections(
        title: "모집 예정인 활동", sub: "시작이 가까운 순", store: upcoming, items: upcomingItems,
        today: today)
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .overlay {
      if hasNoItems {
        ContentUnavailableView("지금 모집하는 활동이 없어요", systemImage: "tray")
          .allowsHitTesting(false)
      }
    }
    .refreshable { await refreshAll() }
  }

  // MARK: 묶음

  @ViewBuilder
  private func feedSections(
    title: String, sub: String, store: ActivityFeedStore, items: [ActivitySummary],
    today: CalendarDay
  ) -> some View {
    switch store.status {
    case .loaded where items.isEmpty:
      // 안내할 동작이 없는 빈 묶음은 그리지 않는다
      EmptyView()
    case .loaded:
      sectionTitleRow(title, sub: sub)
      ForEach(ActivityLabels.groupByDay(items, status: store.recruitmentStatus)) { group in
        Section {
          ForEach(group.items) { activity in
            row(activity, isLast: activity.id == items.last?.id, in: store)
          }
        } header: {
          if let day = group.day {
            Text(day.text(.full, today: today))
              .font(.dearby(.headline))
              .foregroundStyle(Color(.textPrimary))
              .textCase(nil)
          }
        }
      }
      moreFooter(store)
    case .failed:
      sectionTitleRow(title, sub: sub)
      Section {
        failureRow(store.failureMessage ?? "") { Task { await store.refresh(using: session) } }
      }
    case .idle, .loading:
      sectionTitleRow(title, sub: sub)
      Section {
        ForEach(0..<3, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
        }
      }
    }
  }

  private func row(_ activity: ActivitySummary, isLast: Bool, in store: ActivityFeedStore)
    -> some View
  {
    NavigationLink(value: ActivityDestination(activity)) {
      ActivityRow(activity: activity)
        .matchedTransitionSource(id: activity.id, in: zoomSource)
    }
    .listRowInsets(.dearbyRow)
    .onAppear {
      if isLast {
        Task { await store.loadMore(using: session) }
      }
    }
  }

  @ViewBuilder
  private func moreFooter(_ store: ActivityFeedStore) -> some View {
    switch store.moreState {
    case .idle:
      EmptyView()
    case .loading:
      Section {
        ProgressView()
          .frame(maxWidth: .infinity)
          .listRowSeparator(.hidden)
          .accessibilityLabel("더 불러오는 중")
      }
    case .failed:
      Section {
        failureRow("더 불러오지 못했어요") { Task { await store.retryLoadMore(using: session) } }
      }
    }
  }

  private func failureRow(_ message: String, retry: @escaping () -> Void) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(message)
        .font(.dearby(.body))
        .foregroundStyle(Color(.textSecondary))
      Button("다시 시도", action: retry)
        .buttonStyle(.bordered)
    }
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
  }

  /// 큰 섹션 제목(시안 `h2`, 22/700). 날짜 머리가 고정되어도 이 제목이 함께 따라오지 않도록 머리 없는 묶음의 한 줄로 둔다
  private func sectionTitleRow(_ title: String, sub: String) -> some View {
    Section {
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .font(.dearby(.section))
          .foregroundStyle(Color(.textPrimary))
          .accessibilityAddTraits(.isHeader)
        Text(sub)
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
      }
      .listRowInsets(
        EdgeInsets(
          top: 16, leading: DearbyMetrics.screenHorizontal, bottom: 0,
          trailing: DearbyMetrics.screenHorizontal)
      )
      .listRowSeparator(.hidden)
    }
  }

  // MARK: 불러오기

  private func loadIfNeeded() async {
    async let first: Void = open.loadIfNeeded(using: session)
    async let second: Void = upcoming.loadIfNeeded(using: session)
    _ = await (first, second)
  }

  /// 두 목록을 병렬로 다시 받는다. 보이는 목록이 있는데 실패했으면 토스트로 알린다
  private func refreshAll() async {
    // 보이던 목록이 있었는데 실패한 쪽만 토스트로 알린다(없던 쪽은 그 자리의 다시 시도 줄이 말한다)
    let hadOpen = !open.items.isEmpty
    let hadUpcoming = !upcoming.items.isEmpty
    async let first = open.refresh(using: session)
    async let second = upcoming.refresh(using: session)
    let (openSucceeded, upcomingSucceeded) = await (first, second)
    if (!openSucceeded && hadOpen) || (!upcomingSucceeded && hadUpcoming) {
      toast = ToastMessage("새로 고치지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }
}

#Preview {
  HomeView()
    .environment(SessionStore())
}
