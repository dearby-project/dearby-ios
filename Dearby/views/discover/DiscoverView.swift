import SwiftUI

/// 발견 탭의 루트(계약 02 "발견", 서버 discover.md, 웹 docs/flows/discover.md): 공개된 활동과 조직을 둘러본다. 로그인하지 않아도 열린다.
/// 위에서 아래로 검색 → 맞춤 대기열 카드(로그인한 회원만) → 분야로 찾기 → 곧 모집해요(시작이 가까운 순, 줄마다 "열리면 알림") → 조직.
/// 분야를 고른 동안에는 "곧 모집해요" 자리에 "{분야} 활동"(모집 중 먼저, 이어서 모집 예정)이 오고 조직도 그 분야 것만 남는다. 다시 누르면 푼다.
/// 지금 모집 중인 활동의 목록은 홈에 있다. 보여 줄 것이 없는 묶음은 그리지 않는다.
/// 한 줄은 프로그램(계약의 시리즈) 하나이고 대표 회차를 홈의 활동 행 그대로 보인다(일정 줄은 남은 날: `모집 시작 12월 1일 (화) D-15`). 묶음마다 처음 다섯 줄만 보이고 "모두 보기"로 그 자리에서 편다.
/// 검색어를 넣으면 묶음 대신 검색 결과(활동 · 시리즈 · 조직)를 보인다
struct DiscoverView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openLogin) private var openLogin

  @State private var upcoming = DiscoverFeedStore(recruitmentStatus: .upcoming)
  /// 분야를 고른 동안의 목록(모집 중 → 모집 예정 → 지난 시리즈)
  @State private var inField = DiscoverFeedStore()
  /// "전체" 칩을 고른 동안의 목록: 분야 없이 모든 공개 시리즈를 같은 순서로
  @State private var inAll = DiscoverFeedStore()
  @State private var allSelected = false
  @State private var browse = DiscoverBrowseStore()
  @State private var regions = RegionStore()
  /// 지역으로 찾기 칩을 눌러 연 목록 화면의 첫 조건
  @State private var regionChoice: RegionChoice?
  @State private var search = DiscoverSearchModel()
  #if DEBUG
    @State private var query = DebugFixtures.value("SEARCH") ?? ""
  #else
    @State private var query = ""
  #endif
  /// 검색 막대가 열려 있는지. 뒤로 가기가 검색어를 비우면서 막대와 키보드도 닫는다
  @State private var isSearchPresented = false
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
  private var feed: DiscoverFeedStore {
    field != nil ? inField : allSelected ? inAll : upcoming
  }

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
      // 검색어가 있으면 제목은 "검색"이고 머리에 뒤로 가기가 있다(계약 02 "검색 중인 상태")
      .dearbyLeadingTitle(isSearching ? "검색" : "발견")
      .toolbar {
        if isSearching {
          ToolbarItem(placement: .topBarLeading) {
            Button {
              query = ""
              isSearchPresented = false
            } label: {
              Label("뒤로", systemImage: "chevron.backward")
            }
            .accessibilityHint("검색을 닫고 발견으로 돌아가요")
          }
        }
      }
      .dearbyDetailDestinations()
      .navigationDestination(item: $regionChoice) {
        RegionFilterView(initial: $0, regions: regions)
      }
      .dearbyToast($toast)
      // 검색은 탭 막대 바로 위 하단 유리 캡슐이고 스크롤하면 돋보기로 줄어든다(시안 ⑬ · ⑬-s, iOS 26 `searchToolbarBehavior(.minimize)`)
      .searchable(text: $query, isPresented: $isSearchPresented, prompt: "활동, 조직 검색")
      .searchToolbarBehavior(.minimize)
      .refreshable { await reload() }
      // 로그인 · 로그아웃마다 다시 받아 줄의 "열리면 알림"을 맞춘다. 스택 안쪽이라 상세에서 돌아올 때도 돈다(오래됐을 때만 다시 받는다)
      .task(id: session.userID) {
        async let lines: Void = feed.loadIfNeeded(using: session)
        if browse.fields.isEmpty { await browse.loadFields(using: session) }
        await regions.loadIfNeeded(using: session)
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
    }
  }

  // MARK: 둘러보기

  @ViewBuilder
  private var browseSections: some View {
    if session.userID != nil {
      Section {
        QueueEntryCard(closeTitle: "닫기")
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
      }
    }
    if !browse.fields.isEmpty {
      DearbySectionTitleRow(title: "분야로 찾기")
      Section {
        ScrollView(.horizontal) {
          HStack(spacing: 8) {
            Button("전체") { selectAll(!allSelected) }
              .buttonStyle(.dearby(allSelected ? .primary : .mint, size: .small))
              .accessibilityAddTraits(allSelected ? .isSelected : [])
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
    regionSections
    lineSections
    organizationSections
  }

  /// "지역으로 찾기": 내 주변 · 온라인 · 활동이 있는 시 · 도(많은 순). 눌러서 조건별 목록 화면을 연다.
  /// 위치 권한은 "내 주변"을 눌러 그 화면이 열린 뒤에 처음 묻는다
  private var regionSections: some View {
    Group {
      DearbySectionTitleRow(title: "지역으로 찾기")
      Section {
        ScrollView(.horizontal) {
          HStack(spacing: 8) {
            Button("내 주변") { regionChoice = .nearby }
              .buttonStyle(.dearby(.mint, size: .small))
            Button("온라인") { regionChoice = .online }
              .buttonStyle(.dearby(.mint, size: .small))
            ForEach(regions.provinces) { region in
              Button(region.code) { regionChoice = .province(region.code) }
                .buttonStyle(.dearby(.mint, size: .small))
                .accessibilityLabel("\(region.code), 활동 \(region.programCount)개")
            }
          }
          .padding(.horizontal, DearbyMetrics.screenHorizontal)
        }
        .scrollIndicators(.hidden)
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
      }
    }
  }

  /// "곧 모집해요" 또는 "{분야} 활동"
  @ViewBuilder
  private var lineSections: some View {
    let title = field.map { "\($0.name) 활동" } ?? (allSelected ? "전체" : "곧 모집해요")
    let sub = field == nil && !allSelected ? "시작이 가까운 순" : "모집 중, 모집 예정, 지난 시리즈 순"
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
      Section {
        ForEach(shown) { line in
          let isUpcoming = line.activity.recruitmentStatus == .upcoming
          DiscoverLineRow(
            activity: line.activity,
            alert: isUpcoming ? line.recruitmentAlert ?? false : nil,
            isChangingAlert: changingAlert == line.id,
            follow: PastSeriesFollow(
              isOn: feed.followedProgramIDs.contains(line.activity.program.id),
              isBusy: feed.busyFollowIDs.contains(line.activity.program.id)
            ) { toggleFollow(line.activity.program.id) }
          ) { toggleAlert(line.id, isOn: line.recruitmentAlert ?? false) }
          .listRowInsets(.dearbyRow)
          .onAppear {
            if showsAllLines, line.id == feed.lines.last?.id {
              Task { await feed.loadMore(using: session) }
            }
          }
        }
      }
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
        // 서버 순서(모집 중 → 모집 예정 → 지난 활동) 그대로이고 줄마다 남은 날을, 지난 활동은 종료 날짜 줄을 쓴다
        Section {
          ForEach(search.activities) { activity in
            NavigationLink(value: ActivityDestination(activity)) {
              ActivityRow(activity: activity, style: .countdown)
            }
            .listRowInsets(.dearbyRow)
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

  // MARK: 동작

  /// "전체" 칩: 분야를 풀고 분야 없는 전체 목록을 연다. 다시 누르면 푼다. 조직은 분야를 고르지 않았을 때와 같다
  private func selectAll(_ on: Bool) {
    let hadField = field != nil
    field = nil
    allSelected = on
    showsAllLines = false
    showsAllOrganizations = false
    Task {
      async let organizations: Void =
        hadField
        ? browse.loadOrganizations(fieldID: nil, using: session) : ()
      if on {
        await inAll.loadIfNeeded(using: session)
      } else {
        await upcoming.loadIfNeeded(using: session)
      }
      _ = await organizations
    }
  }

  private func select(_ item: DiscoverField?) {
    field = item
    allSelected = false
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
      toast = .failure("새로 고치지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }

  /// 지난 시리즈의 "시리즈 팔로우"를 걸거나 푼다. 로그아웃 상태면 로그인 시트를 거쳐 이어서 건다
  private func toggleFollow(_ programID: String) {
    let feed = feed
    let session = session
    openLogin {
      Task { @MainActor in
        if let failure = await feed.toggleProgramFollow(programID: programID, using: session) {
          toast = .failure(failure)
        }
      }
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
          // 알림이 필요한 동작 직후라 이때 기기 알림 권한을 처음 묻는다
          if !isOn { await PushCenter.shared.requestAuthorizationIfNeeded() }
        } catch SessionError.signedOut {
        } catch {
          toast = .failure(RecruitmentAlert.failureMessage(for: error))
        }
      }
    }
  }
}

/// 발견의 한 줄: 홈의 활동 행 그대로이고, 모집 예정이면 글 열 아래에 "열리면 알림" 단추가 붙는다(`alert`가 nil이면 단추가 없다).
/// 행을 누르면 대표 회차의 활동 상세로 가고 단추는 따로 눌린다
struct DiscoverLineRow: View {
  let activity: ActivitySummary
  let alert: Bool?
  let isChangingAlert: Bool
  /// 기준점에서의 거리(`1.2km`). 위치 조건으로 거른 목록만 준다
  var distance: String?
  /// 지난 시리즈(대표 회차가 모집 마감)의 "시리즈 팔로우" 상태. 지난 시리즈 줄이 아니면 단추가 없다
  var follow: PastSeriesFollow?
  let onToggleAlert: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      NavigationLink(value: ActivityDestination(activity)) {
        ActivityRow(activity: activity, style: .series, distance: distance)
      }
      // 썸네일 열(64)과 간격(12) 뒤, 글 열에 맞춘다
      if let alert {
        RecruitmentAlertButton(isOn: alert, isBusy: isChangingAlert, action: onToggleAlert)
          .padding(.leading, 76)
      } else if activity.recruitmentStatus == .closed, let follow {
        SeriesFollowButton(isOn: follow.isOn, isBusy: follow.isBusy, action: follow.action)
          .padding(.leading, 76)
      }
    }
  }
}

/// 지난 시리즈 줄의 팔로우 단추에 넘기는 값
struct PastSeriesFollow {
  let isOn: Bool
  let isBusy: Bool
  let action: () -> Void
}

/// 지난 시리즈 줄의 "시리즈 팔로우"(다음 기수가 열리면 알림). 맞춤 대기열의 모집 마감 카드와 같은 말: 걸기 전 `시리즈 팔로우`, 건 뒤 `팔로잉`
struct SeriesFollowButton: View {
  let isOn: Bool
  var isBusy = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 4) {
        Image(systemName: isOn ? "checkmark" : "plus")
          .accessibilityHidden(true)
        Text(isOn ? "팔로잉" : "시리즈 팔로우")
      }
    }
    .buttonStyle(.dearby(isOn ? .outline : .mint, size: .small))
    .disabled(isBusy)
    .accessibilityLabel("시리즈 팔로우")
    .accessibilityValue(isOn ? "켜짐" : "꺼짐")
    .accessibilityHint(isOn ? "누르면 팔로우를 취소해요" : "다음 기수가 열리면 알림을 받아요")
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
    .dearbyCompactRow()
    .accessibilityElement(children: .combine)
  }
}

#Preview {
  DiscoverView()
    .environment(SessionStore())
}
