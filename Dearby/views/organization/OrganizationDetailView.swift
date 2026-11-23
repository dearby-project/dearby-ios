import SwiftUI

/// 조직 화면(시안 ⑦): `GET /v1/organizations/{id}`로 머리와 조직 경로 줄을, `/programs`로 개수 줄과 프로그램 행(최근 활동 순, 끝에서 이어 받기)을,
/// `/children`으로 하위 조직 행을, `/registered-programs`로 소속 회원이 이 조직에 등록한 프로그램(`이 조직에 등록된 활동`)을 받는다. 개수 줄은 `프로그램 수 · 모집 중 · 지난 활동`(서버 program.md)이다.
/// 프로그램이나 하위 조직이 없으면 그 묶음은 안내할 동작이 없어 그리지 않는다(시안의 "하위 조직이 없어요" 줄도 같은 까닭으로 뺐다).
/// 프로그램 행은 프로그램 화면으로, 하위 조직 행과 경로의 상위 조직은 조직 화면으로 같은 `NavigationStack` 안에서 이어진다
struct OrganizationDetailView: View {
  @Environment(SessionStore.self) private var session
  @State private var detail: PublicDetailStore<Organization>
  @State private var programs: OrganizationProgramsStore
  @State private var children: OrganizationChildrenStore
  @State private var follow: FollowStore
  /// 조직 위치 기준 반경 10km의 주변 활동(처음 5개)
  @State private var nearby: DiscoverFeedStore
  @State private var toast: ToastMessage?
  @State private var ancestor: PushedOrganization?
  /// 이 조직(과 하위 조직)에 등록된 프로그램. 받기 전이거나 못 받았으면 nil
  @State private var registered: [Program]?
  private let id: String
  private let summary: OrganizationSummary?

  init(destination: OrganizationDestination) {
    id = destination.id
    summary = destination.summary
    _detail = State(
      initialValue: PublicDetailStore<Organization>(
        path: "/v1/organizations/\(destination.id)", subject: "조직"))
    _programs = State(initialValue: OrganizationProgramsStore(organizationID: destination.id))
    _children = State(initialValue: OrganizationChildrenStore(id: destination.id))
    _follow = State(initialValue: FollowStore(target: .organization(destination.id)))
    _nearby = State(
      initialValue: .nearOrganization(
        id: destination.id, radius: RegionLabels.defaultRadius, pageSize: 5))
  }

  private var head: OrganizationSummary? { detail.value?.summary ?? summary }

  var body: some View {
    ZStack {
      list
      if detail.isNotFound {
        ContentUnavailableView("찾을 수 없는 조직이에요", systemImage: "questionmark.folder")
          .background(Color(.screenBackground))
      }
      // 요약 없이 바로 열었다가(링크) 못 받았으면 보여 줄 것이 없어 화면 전체가 실패다
      if case .failed(let message) = detail.status, summary == nil {
        ContentUnavailableView {
          Label("조직을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
        } description: {
          Text(message)
        } actions: {
          Button("다시 시도") { Task { await load() } }
            .buttonStyle(.dearby())
        }
        .background(Color(.screenBackground))
      }
    }
    .background(Color(.screenBackground))
    .navigationTitle("")
    .navigationBarTitleDisplayMode(.inline)
    .toolbarVisibility(.hidden, for: .tabBar)
    .toolbar {
      // 이름을 알기 전에는 단추를 두지 않는다(빈 유리 알약이 먼저 뜨지 않게)
      if let head {
        ToolbarItem(placement: .topBarTrailing) {
          DetailShareLink(target: .organization(id: id), title: head.name)
        }
      }
    }
    .dearbyToast($toast)
    .task { await loadIfNeeded() }
    // 응답이 오면 팔로우 상태를 채운다
    .onChange(of: detail.value) { _, organization in
      follow.adopt(followerCount: organization?.followerCount, following: organization?.following)
    }
    // 로그인 · 로그아웃하면 내 팔로우 상태가 달라져 페이지를 다시 받는다
    .onChange(of: session.userID) { Task { await detail.load(using: session) } }
  }

  private var list: some View {
    let today = CalendarDay.today()
    return ScrollView {
      // 묶음은 카드이고 사이는 28(시안 `.sect`)이다
      LazyVStack(alignment: .leading, spacing: DearbyMetrics.sectionSpacing) {
        if let head {
          OrganizationHeadView(
            summary: head, ancestors: detail.value?.ancestors, counts: counts, follow: follow,
            toast: $toast
          ) { ancestor = PushedOrganization(destination: OrganizationDestination($0)) }
        }
        if !detail.isNotFound {
          switch detail.status {
          case .loading where summary == nil:
            ProgressView()
              .frame(maxWidth: .infinity)
              .accessibilityLabel("불러오는 중")
          default:
            EmptyView()
          }
          NearbyActivitiesSection(
            organizationID: id, organizationName: head?.name ?? "조직", feed: nearby)
          programSections(today: today)
          registeredSections(today: today)
          childSections
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 24)
    }
    .navigationDestination(item: $ancestor) {
      OrganizationDetailView(destination: $0.destination)
    }
    .refreshable { await load() }
  }

  /// 프로그램 목록이 오면 개수 줄을 그린다(첫 쪽의 합계)
  private var counts: [DearbyCountLine.Item] {
    guard programs.status == .loaded, let counts = programs.counts else { return [] }
    return ProgramLabels.organizationCounts(totalCount: programs.totalCount, counts)
  }

  // MARK: 프로그램

  @ViewBuilder
  private func programSections(today: CalendarDay) -> some View {
    switch programs.status {
    case .loading:
      DearbySectionCard {
        ForEach(0..<3, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0)
        }
      }
    case .failed(let message):
      DearbySectionCard(title: "프로그램") {
        DearbyFailureRow(message: message) { Task { await programs.refresh(using: session) } }
      }
    case .loaded where programs.items.isEmpty:
      EmptyView()
    case .loaded:
      DearbySectionCard(title: "프로그램") {
        ForEach(Array(programs.items.enumerated()), id: \.element.id) { index, program in
          if index > 0 { DearbyCardRowDivider() }
          NavigationLink(value: ProgramDestination(program)) {
            OrganizationProgramRow(program: program, today: today)
          }
          .dearbyCardRowLink()
          .onAppear {
            if program.id == programs.items.last?.id {
              Task { await programs.loadMore(using: session) }
            }
          }
        }
      }
      DearbyMoreFooter(state: programs.moreState) {
        Task { await programs.retryLoadMore(using: session) }
      }
    }
  }

  // MARK: 등록된 활동

  /// 소속 회원이 이 조직에 등록한 프로그램(계약 "소속 회원이 연 활동"). 없으면 그리지 않는다
  @ViewBuilder
  private func registeredSections(today: CalendarDay) -> some View {
    if let registered, !registered.isEmpty {
      DearbySectionCard(title: "이 조직에 등록된 활동") {
        Text("소속 회원이 연 활동이에요. 조직이 공식으로 주최한 것은 아니에요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
        ForEach(Array(registered.enumerated()), id: \.element.id) { index, program in
          if index > 0 { DearbyCardRowDivider() }
          NavigationLink(value: ProgramDestination(program)) {
            OrganizationProgramRow(program: program, today: today)
          }
          .dearbyCardRowLink()
        }
      }
    }
  }

  // MARK: 하위 조직

  @ViewBuilder
  private var childSections: some View {
    switch children.status {
    case .loading:
      EmptyView()
    case .failed(let message):
      DearbySectionCard(title: "하위 조직") {
        DearbyFailureRow(message: message) { Task { await children.load(using: session) } }
      }
    case .loaded where children.items.isEmpty:
      EmptyView()
    case .loaded:
      DearbySectionCard(title: "하위 조직") {
        ForEach(Array(children.items.enumerated()), id: \.element.id) { index, child in
          if index > 0 { DearbyCardRowDivider() }
          NavigationLink(value: OrganizationDestination(child)) {
            ChildOrganizationRow(organization: child)
          }
          .dearbyCardRowLink()
        }
      }
    }
  }

  // MARK: 불러오기

  /// 화면이 나타날 때: 받지 못한 것만 받는다(상세에서 돌아올 때마다 목록 순서가 바뀌지 않게)
  private func loadIfNeeded() async {
    async let head: Void = loadDetailIfNeeded()
    async let list: Void = loadProgramsIfNeeded()
    async let sub: Void = loadChildrenIfNeeded()
    async let members: Void = loadRegisteredIfNeeded()
    async let near: Void = loadNearbyIfNeeded()
    _ = await (head, list, sub, members, near)
  }

  private func loadRegisteredIfNeeded() async {
    if registered == nil {
      registered = await RegisteredPrograms.load(organizationID: id, using: session)
    }
  }

  /// 주변 활동: 한 번만 받는다. 조직 위치를 모르거나 못 받으면 묶음이 그려지지 않는다
  private func loadNearbyIfNeeded() async {
    if nearby.status == .idle { await nearby.refresh(using: session) }
  }

  private func loadDetailIfNeeded() async {
    if detail.value == nil { await detail.load(using: session) }
  }

  private func loadProgramsIfNeeded() async {
    if programs.status != .loaded { await programs.refresh(using: session) }
  }

  private func loadChildrenIfNeeded() async {
    if case .loaded = children.status { return }
    await children.load(using: session)
  }

  private func load() async {
    async let head: Void = detail.load(using: session)
    async let list: Void = programs.refresh(using: session)
    async let sub: Void = children.load(using: session)
    async let members = RegisteredPrograms.load(organizationID: id, using: session)
    async let near: Bool = nearby.refresh(using: session)
    _ = await (head, list, sub, near)
    registered = await members ?? registered
  }
}
