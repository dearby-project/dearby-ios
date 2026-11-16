import SwiftUI

/// 발견 탭의 루트(계약 02 "발견", 서버 discover.md, 웹 docs/flows/discover.md): 공개된 활동과 조직을 둘러본다. 로그인하지 않아도 열린다.
/// 위에서 아래로 검색 → 맞춤 대기열 카드(로그인한 회원만) → 분야로 찾기 → 곧 모집해요(시작이 가까운 순, 줄마다 "열리면 알림") → 조직.
/// 분야를 고른 동안에는 "곧 모집해요" 자리에 "{분야} 활동"(모집 중 먼저, 이어서 모집 예정)이 오고 조직도 그 분야 것만 남는다. 다시 누르면 푼다.
/// 지금 모집 중인 활동의 목록은 홈에 있다. 보여 줄 것이 없는 묶음은 그리지 않는다.
/// 한 줄은 프로그램(계약의 시리즈) 하나이고 대표 회차를 홈의 활동 행 그대로 보인다. 묶음마다 처음 다섯 줄만 보이고 "모두 보기"로 그 자리에서 편다.
/// 검색어를 넣으면 묶음 대신 검색 결과(활동 · 시리즈 · 조직)를 보인다
struct DiscoverView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openLogin) private var openLogin

  @State private var upcoming = DiscoverFeedStore(recruitmentStatus: .upcoming)
  /// 분야를 고른 동안의 목록(모집 중 → 모집 예정)
  @State private var inField = DiscoverFeedStore()
  @State private var browse = DiscoverBrowseStore()
  @State private var search = DiscoverSearchModel()
  @State private var queue = MatchQueueModel()
  #if DEBUG
    @State private var query = DebugFixtures.value("SEARCH") ?? ""
  #else
    @State private var query = ""
  #endif
  @State private var field: DiscoverField?
  @State private var showsAllLines = false
  @State private var showsAllOrganizations = false
  @State private var changingAlert: String?
  @State private var toast: ToastMessage?

  /// 묶음마다 처음 보여 주는 줄 수
  private static let preview = 5

  private var isSearching: Bool {
    !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }
  private var feed: DiscoverFeedStore { field == nil ? upcoming : inField }

  var body: some View {
    NavigationStack {
      List {
        Group {
          if isSearching {
            searchSections
          } else {
            browseSections
          }
        }
        // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
        .dearbyRowSurface()
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("발견")
      .dearbyDetailDestinations()
      .dearbyToast($toast)
      .searchable(text: $query, prompt: "활동, 조직 검색")
      .refreshable { await reload() }
      .fullScreenCover(
        isPresented: Binding(get: { queue.isOpen }, set: { if !$0 { queue.close() } })
      ) {
        MatchQueueView(model: queue)
      }
      // 로그인 · 로그아웃마다 다시 받아 줄의 "열리면 알림"을 맞춘다. 스택 안쪽이라 상세에서 돌아올 때도 돈다(오래됐을 때만 다시 받는다)
      .task(id: session.userID) {
        async let lines: Void = feed.loadIfNeeded(using: session)
        if browse.fields.isEmpty { await browse.loadFields(using: session) }
        #if DEBUG
          // 가짜 상태: 분야 하나를 고른 모습, 묶음을 편 모습으로 시작한다
          if DebugFixtures.value("FIELD") != nil, field == nil, let first = browse.fields.first {
            select(first)
          }
          if DebugFixtures.value("EXPAND") != nil {
            showsAllLines = true
            showsAllOrganizations = true
          }
        #endif
        if browse.organizations.isEmpty {
          await browse.loadOrganizations(fieldID: field?.id, using: session)
        }
        _ = await lines
      }
      .task(id: query) { await search.search(query, using: session) }
      .onChange(of: session.userID) { queue = MatchQueueModel() }
    }
  }

  // MARK: 둘러보기

  @ViewBuilder
  private var browseSections: some View {
    if session.userID != nil {
      Section {
        QueueEntryCard(
          programs: queue.programs, subtitle: "프로그램 \(queue.total)개 중 \(queue.seen)개 봤어요",
          isSignedIn: true
        ) { queue.open() }
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
      }
    }
    if !browse.fields.isEmpty {
      DearbySectionTitleRow(title: "분야로 찾기")
      Section {
        ScrollView(.horizontal) {
          HStack(spacing: 8) {
            ForEach(browse.fields) { item in
              let isSelected = item.id == field?.id
              Button(item.name) { select(isSelected ? nil : item) }
                .buttonStyle(.dearby(isSelected ? .primary : .mint, size: .small))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
          }
          .padding(.horizontal, DearbyMetrics.screenHorizontal)
        }
        .scrollIndicators(.hidden)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
      }
    }
    lineSections
    organizationSections
  }

  /// "곧 모집해요" 또는 "{분야} 활동"
  @ViewBuilder
  private var lineSections: some View {
    let title = field.map { "\($0.name) 활동" } ?? "곧 모집해요"
    let sub = field == nil ? "시작이 가까운 순" : "모집 중, 모집 예정 순"
    switch feed.status {
    case .loaded where feed.lines.isEmpty:
      // 분야도 조직도 줄도 없으면 화면이 비지 않게 한 줄 빈 표시를 둔다. 그 밖에는 묶음을 그리지 않는다
      if browse.fields.isEmpty, browse.organizations.isEmpty {
        Section {
          DearbyEmptyLine(text: "아직 모집 중이거나 모집 예정인 활동이 없어요", systemImage: "tray")
        }
      }
    case .loaded:
      DearbySectionTitleRow(title: title, sub: sub)
      let shown = showsAllLines ? feed.lines : Array(feed.lines.prefix(Self.preview))
      lineGroups(shown.filter { $0.activity.recruitmentStatus != .upcoming }, status: .open)
      lineGroups(shown.filter { $0.activity.recruitmentStatus == .upcoming }, status: .upcoming)
      if showsAllLines {
        DearbyMoreFooter(state: feed.moreState, centered: true) {
          Task { await feed.retryLoadMore(using: session) }
        }
      } else if feed.totalCount > shown.count {
        showAllRow("\(title) 모두 보기") { showsAllLines = true }
      }
    case .failed:
      DearbySectionTitleRow(title: title, sub: sub)
      Section {
        DearbyFailureRow(message: "활동을 불러오지 못했어요", centered: true) {
          Task { await feed.refresh(using: session) }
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

  /// 같은 모집 상태의 줄을 날짜 소제목(모집 중은 마감일, 모집 예정은 시작일)으로 묶는다(홈과 같다)
  @ViewBuilder
  private func lineGroups(_ lines: [DiscoverLine], status: RecruitmentStatus) -> some View {
    let today = CalendarDay.today()
    let alerts = Dictionary(
      lines.map { ($0.id, $0.recruitmentAlert ?? false) }, uniquingKeysWith: { first, _ in first })
    ForEach(ActivityLabels.groupByDay(lines.map(\.activity), status: status)) { group in
      Section {
        ForEach(group.items) { activity in
          DiscoverLineRow(
            activity: activity,
            alert: status == .upcoming ? alerts[activity.id] ?? false : nil,
            isChangingAlert: changingAlert == activity.id
          ) { toggleAlert(activity.id, isOn: alerts[activity.id] ?? false) }
          .listRowInsets(.dearbyRow)
          .onAppear {
            if showsAllLines, activity.id == feed.lines.last?.id {
              Task { await feed.loadMore(using: session) }
            }
          }
        }
      } header: {
        if let day = group.day { DearbyDayHeader(day: day, today: today) }
      }
    }
  }

  @ViewBuilder
  private var organizationSections: some View {
    if !browse.organizations.isEmpty {
      DearbySectionTitleRow(title: "조직")
      let shown =
        showsAllOrganizations
        ? browse.organizations : Array(browse.organizations.prefix(Self.preview))
      Section {
        ForEach(shown) { organization in
          NavigationLink(value: OrganizationDestination(organization.summary)) {
            DiscoverOrganizationRow(organization: organization)
          }
          .listRowInsets(.dearbyRow)
        }
      }
      if browse.organizations.count > shown.count {
        showAllRow("조직 모두 보기") { showsAllOrganizations = true }
      }
    }
  }

  /// 묶음 끝의 "모두 보기": 따로 화면을 열지 않고 그 자리에서 편다(웹과 같다)
  private func showAllRow(_ spoken: String, action: @escaping () -> Void) -> some View {
    Section {
      Button("모두 보기", action: action)
        .buttonStyle(.dearby(.mint, size: .small))
        .frame(maxWidth: .infinity)
        .accessibilityLabel(spoken)
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)
    }
  }

  // MARK: 검색

  @ViewBuilder
  private var searchSections: some View {
    let today = CalendarDay.today()
    switch search.status {
    case .loaded where search.isEmpty:
      Section {
        DearbyEmptyLine(
          text: "‘\(query.trimmingCharacters(in: .whitespacesAndNewlines))’에 맞는 활동이나 조직이 없어요",
          systemImage: "magnifyingglass")
      }
    case .loaded:
      if !search.activities.isEmpty {
        DearbySectionTitleRow(title: "활동")
        // 서버 순서(모집 중 → 모집 예정 → 지난 활동)대로, 모집 줄은 날짜 소제목으로 묶고 지난 활동은 종료 날짜 줄을 쓴다
        searchGroups(search.activities.filter { $0.recruitmentStatus == .open }, status: .open)
        searchGroups(
          search.activities.filter { $0.recruitmentStatus == .upcoming }, status: .upcoming)
        let past = search.activities.filter {
          $0.recruitmentStatus != .open && $0.recruitmentStatus != .upcoming
        }
        if !past.isEmpty {
          Section {
            ForEach(past) { activity in
              NavigationLink(value: ActivityDestination(activity)) {
                ActivityRow(activity: activity, style: .past(today: today))
              }
              .listRowInsets(.dearbyRow)
            }
          }
        }
      }
      if !search.programs.isEmpty {
        DearbySectionTitleRow(title: "시리즈")
        Section {
          ForEach(search.programs) { program in
            NavigationLink(value: ProgramDestination(program)) {
              OrganizationProgramRow(program: program, today: today)
            }
            .listRowInsets(.dearbyRow)
          }
        }
      }
      if !search.organizations.isEmpty {
        DearbySectionTitleRow(title: "조직")
        Section {
          ForEach(search.organizations) { organization in
            NavigationLink(value: OrganizationDestination(organization)) {
              ChildOrganizationRow(organization: organization)
            }
            .listRowInsets(.dearbyRow)
          }
        }
      }
    case .failed:
      Section {
        DearbyFailureRow(message: "검색하지 못했어요. 잠시 뒤 다시 시도해 주세요", centered: true) {
          Task { await search.search(query, using: session) }
        }
      }
    case .idle, .searching:
      Section {
        ForEach(0..<3, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
        }
      }
    }
  }

  @ViewBuilder
  private func searchGroups(_ activities: [ActivitySummary], status: RecruitmentStatus)
    -> some View
  {
    let today = CalendarDay.today()
    ForEach(ActivityLabels.groupByDay(activities, status: status)) { group in
      Section {
        ForEach(group.items) { activity in
          NavigationLink(value: ActivityDestination(activity)) {
            ActivityRow(activity: activity)
          }
          .listRowInsets(.dearbyRow)
        }
      } header: {
        if let day = group.day { DearbyDayHeader(day: day, today: today) }
      }
    }
  }

  // MARK: 동작

  private func select(_ item: DiscoverField?) {
    field = item
    showsAllLines = false
    showsAllOrganizations = false
    Task {
      async let organizations: Void = browse.loadOrganizations(fieldID: item?.id, using: session)
      if let item {
        await inField.select(fieldID: item.id, using: session)
      } else {
        await upcoming.loadIfNeeded(using: session)
      }
      _ = await organizations
    }
  }

  private func reload() async {
    async let lines = feed.refresh(using: session)
    async let fields: Void = browse.loadFields(using: session)
    await browse.loadOrganizations(fieldID: field?.id, using: session)
    let (succeeded, _) = await (lines, fields)
    if !succeeded, !feed.lines.isEmpty {
      toast = ToastMessage("새로 고치지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }

  /// "열리면 알림"을 걸거나 푼다. 로그아웃 상태면 로그인 시트를 거쳐 이어서 건다
  private func toggleAlert(_ activityID: String, isOn: Bool) {
    let feed = feed
    let session = session
    openLogin {
      Task { @MainActor in
        changingAlert = activityID
        defer { changingAlert = nil }
        do {
          try await RecruitmentAlert.set(!isOn, activityID: activityID, using: session)
          feed.setAlert(!isOn, activityID: activityID)
        } catch SessionError.signedOut {
        } catch {
          toast = ToastMessage(RecruitmentAlert.failureMessage(for: error))
        }
      }
    }
  }
}

/// 발견의 한 줄: 홈의 활동 행 그대로이고, 모집 예정이면 글 열 아래에 "열리면 알림" 단추가 붙는다(`alert`가 nil이면 단추가 없다).
/// 행을 누르면 대표 회차의 활동 상세로 가고 단추는 따로 눌린다
private struct DiscoverLineRow: View {
  let activity: ActivitySummary
  let alert: Bool?
  let isChangingAlert: Bool
  let onToggleAlert: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      NavigationLink(value: ActivityDestination(activity)) {
        ActivityRow(activity: activity)
      }
      if let alert {
        RecruitmentAlertButton(isOn: alert, isBusy: isChangingAlert, action: onToggleAlert)
          // 썸네일 열(64)과 간격(12) 뒤, 글 열에 맞춘다
          .padding(.leading, 76)
      }
    }
  }
}

/// 발견의 조직 줄: 조직 화면의 하위 조직 행과 같은 썸네일 · 이름에 "활동 n개"가 붙는다
private struct DiscoverOrganizationRow: View {
  let organization: DiscoverOrganization

  var body: some View {
    HStack(spacing: 12) {
      OrganizationThumbnail(organization: organization.summary, size: 64)
      VStack(alignment: .leading, spacing: 2) {
        Text(organization.summary.name)
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
        Text("활동 \(organization.activityCount)개")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
  }
}

#Preview {
  DiscoverView()
    .environment(SessionStore())
}
