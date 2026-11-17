import SwiftUI

/// 프로그램 화면(시안 ⑤⑥): `GET /v1/programs/{id}`로 머리(배너 · 로고 · 이름 · 조직 줄 · 종류 · 태그 · 개수 줄)를,
/// `GET /v1/activities?programId=`로 활동을 받아 모집 중 · 모집 예정 · 지난 활동 세 묶음으로 나눠 그린다(항목의 `recruitmentStatus`).
/// 지난 활동은 서버가 모집이 끝난 활동을 모두(진행 중인 기수 포함) 주는 묶음이라 그 규칙을 앱이 바꾸지 않고, 서버 순서 그대로
/// 기준일 소제목으로 묶는다. 모르는 모집 상태도 지난 활동에 둬서 개수 줄과 어긋나 사라지는 활동이 없게 한다.
/// 빈 묶음은 안내할 동작이 없어 그리지 않는다. 머리에 팔로우 줄(`팔로워 n명` · 팔로우 단추)이 있다.
/// 활동 행은 활동 상세로, 조직 줄은 조직 화면으로 같은 `NavigationStack` 안에서 이어진다
struct ProgramDetailView: View {
  @Environment(SessionStore.self) private var session
  @State private var detail: PublicDetailStore<Program>
  @State private var activities: ActivityFeedStore
  @State private var organization: PushedOrganization?
  @State private var follow: FollowStore
  @State private var toast: ToastMessage?
  /// 이 시리즈를 관련 활동으로 고른 활동들
  @State private var relating: RelatingActivitiesStore
  private let id: String
  private let summary: Program?

  init(destination: ProgramDestination) {
    id = destination.id
    summary = destination.summary
    _detail = State(
      initialValue: PublicDetailStore<Program>(
        path: "/v1/programs/\(destination.id)", subject: "프로그램"))
    _activities = State(
      initialValue: ActivityFeedStore(programID: destination.id, pageSize: 100))
    _relating = State(initialValue: .program(destination.id))
    _follow = State(initialValue: FollowStore(target: .program(destination.id)))
  }

  private var program: Program? { detail.value ?? summary }

  var body: some View {
    ZStack {
      list
      if detail.isNotFound {
        ContentUnavailableView("찾을 수 없는 프로그램이에요", systemImage: "questionmark.folder")
          .background(Color(.screenBackground))
      }
      // 요약 없이 바로 열었다가(링크) 못 받았으면 보여 줄 것이 없어 화면 전체가 실패다
      if case .failed(let message) = detail.status, summary == nil {
        ContentUnavailableView {
          Label("프로그램을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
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
      ToolbarItem(placement: .topBarTrailing) {
        ShareLink(item: ProgramLabels.webURL(path: "/programs", id: id)) {
          Label("공유", systemImage: "square.and.arrow.up")
        }
      }
      .sharedBackgroundVisibility(.hidden)
    }
    .dearbyToast($toast)
    .task { await loadIfNeeded() }
    // 응답이 오면 팔로우 상태를 채운다
    .onChange(of: detail.value) { _, program in
      follow.adopt(followerCount: program?.followerCount, following: program?.following)
    }
    // 로그인 · 로그아웃하면 내 팔로우 상태가 달라져 페이지를 다시 받는다
    .onChange(of: session.userID) { Task { await detail.load(using: session) } }
  }

  private var list: some View {
    let today = CalendarDay.today()
    return List {
      Group {
        if let program {
          Section {
            ProgramHeadView(program: program, follow: follow, toast: $toast) {
              organization = PushedOrganization(destination: OrganizationDestination($0))
            }
            .listRowInsets(.dearbyRow)
            .listRowSeparator(.hidden)
          }
        }
        if !detail.isNotFound {
          switch detail.status {
          case .loading where summary == nil:
            loadingRow
          default:
            EmptyView()
          }
          activitySections(today: today)
          RelatingActivitiesSection(title: "이 시리즈와 관련된 활동", items: relating.items)
          if let url = URL.web(program?.websiteUrl) {
            Section {
              DearbyLinkRow(title: "공식 사이트", url: url)
            }
            .listRowInsets(.dearbyRow)
          }
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .navigationDestination(item: $organization) {
      OrganizationDetailView(destination: $0.destination)
    }
    .refreshable { await load() }
  }

  private var loadingRow: some View {
    Section {
      ProgressView()
        .frame(maxWidth: .infinity)
        .listRowSeparator(.hidden)
        .accessibilityLabel("불러오는 중")
    }
    .listRowInsets(.dearbyRow)
  }

  // MARK: 활동

  @ViewBuilder
  private func activitySections(today: CalendarDay) -> some View {
    switch activities.status {
    case .idle, .loading:
      Section {
        ForEach(0..<3, id: \.self) { index in
          ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
        }
      }
    case .failed:
      Section {
        DearbyFailureRow(message: activities.failureMessage ?? "") {
          Task { await activities.refresh(using: session) }
        }
      }
    case .loaded:
      let items = activities.items
      let open = items.filter { $0.recruitmentStatus == .open }
      let upcoming = items.filter { $0.recruitmentStatus == .upcoming }
      let past = items.filter { $0.recruitmentStatus != .open && $0.recruitmentStatus != .upcoming }
      let lastID = items.last?.id
      group("모집 중", ActivityLabels.groupByDay(open, status: .open), .recruiting, lastID, today)
      group(
        "모집 예정", ActivityLabels.groupByDay(upcoming, status: .upcoming), .recruiting, lastID, today)
      group("지난 활동", ActivityLabels.groupByPastDay(past), .recruiting, lastID, today)
      DearbyMoreFooter(state: activities.moreState) {
        Task { await activities.retryLoadMore(using: session) }
      }
    }
  }

  /// 묶음 하나: 큰 제목 + 날짜 소제목마다 한 섹션. 비었으면 그리지 않는다
  @ViewBuilder
  private func group(
    _ title: String, _ days: [ActivityLabels.DayGroup], _ style: ActivityRow.Style,
    _ lastID: String?, _ today: CalendarDay
  ) -> some View {
    if !days.isEmpty {
      DearbySectionTitleRow(title: title)
      ForEach(days) { group in
        Section {
          ForEach(group.items) { activity in
            NavigationLink(value: ActivityDestination(activity)) {
              ActivityRow(activity: activity, style: style)
            }
            .listRowInsets(.dearbyRow)
            .onAppear {
              if activity.id == lastID {
                Task { await activities.loadMore(using: session) }
              }
            }
          }
        } header: {
          if let day = group.day { DearbyDayHeader(day: day, today: today) }
        }
      }
    }
  }

  // MARK: 불러오기

  /// 화면이 나타날 때: 받지 못한 것과 오래된 것만 받는다(상세에서 돌아올 때마다 목록 순서가 바뀌지 않게)
  private func loadIfNeeded() async {
    async let head: Void = loadDetailIfNeeded()
    async let list: Void = activities.loadIfNeeded(using: session)
    async let others: Void = relating.load(using: session)
    _ = await (head, list, others)
  }

  private func loadDetailIfNeeded() async {
    if detail.value == nil { await detail.load(using: session) }
  }

  /// 머리와 활동을 병렬로 다시 받는다
  private func load() async {
    async let head: Void = detail.load(using: session)
    async let list: Bool = activities.refresh(using: session)
    async let others: Void = relating.load(using: session)
    _ = await (head, list, others)
  }
}
