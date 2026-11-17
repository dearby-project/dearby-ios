import SwiftUI

/// 앱의 루트: 탭 다섯 개(홈 · 발견 · QR · 연락처 · 내 프로필). 탭 막대는 탭 루트에서만 보이고 상세·안쪽 화면·전체 화면 모달에서는 숨긴다(시안 ①-s).
/// 루트에서 아래로 스크롤하면 탭 막대가 줄어들고 맨 위로 오면 원래대로 돌아온다.
/// 로그인 시트와 프로필 만들기 시트는 여기에 하나씩 있다. 로그인 직후 프로필이 없으면 로그인 시트가 닫힌 뒤 만들기 시트를 연다.
/// 로그인이 필요한 일(탭 · 담기 등)을 로그아웃 상태에서 누르면 로그인한 채 시트가 다 닫힌 뒤(만들기 시트가 떴으면 그것까지) 그 일을 이어 한다.
struct RootView: View {
  @Environment(AppRouter.self) private var router
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(CardsStore.self) private var cards
  @Environment(NotificationsStore.self) private var notifications
  @Environment(BlocksStore.self) private var blocks
  @Environment(MatchQueueModel.self) private var queue
  @State private var push = PushCenter.shared
  @State private var quickActions = QuickActionInbox.shared
  @State private var links = LinkInbox.shared
  @State private var claims: GuestClaimCoordinator?
  @AppStorage(ThemeMode.storageKey) private var themeMode = ThemeMode.system
  /// 로그인 시트가 화면에 있는 동안(닫히는 중 포함). 두 시트가 겹쳐 뜨지 않게 한다
  @State private var isLoginSheetOnScreen = false
  /// 로그인 직후 프로필 확인이 끝났다. 로그인 시트도 다 닫혔으면 로그인 뒤 할 일(`finishLogin`)을 한다
  @State private var loginProfileChecked = false

  var body: some View {
    @Bindable var router = router
    TabView(selection: tabSelection) {
      Tab("홈", systemImage: "house", value: .home) { HomeView() }
      Tab("발견", systemImage: "magnifyingglass", value: .discover) { DiscoverView() }
      Tab("QR", systemImage: "qrcode", value: .qr) {
        QRView(isSelected: router.selectedTab == .qr)
      }
      Tab("연락처", systemImage: "person.2", value: .contacts) { ContactsView() }
      Tab("내 프로필", systemImage: "person.crop.circle", value: .profile) { MyProfileView() }
    }
    .tabBarMinimizeBehavior(.onScrollDown)
    // 글꼴을 따로 주지 않은 글(툴바 버튼, 목록 줄, 시트 안)도 Pretendard로 그린다. 시트는 이 환경을 이어받는다
    .font(.dearby(.bodyLarge))
    .preferredColorScheme(themeMode.colorScheme)
    .sheet(isPresented: $router.isLoginSheetPresented, onDismiss: loginSheetDismissed) {
      LoginSheet()
    }
    .sheet(isPresented: $router.isCreateProfileSheetPresented, onDismiss: continueAfterLogin) {
      CreateProfileSheet()
    }
    .sheet(item: $router.presentedProfile) { PublicProfileSheet(handle: $0.handle) }
    // 동아리 등록 요청이 거절됐다는 알림: 설정 › 소속(내 요청 상태)
    .sheet(isPresented: $router.presentsAffiliations) {
      NavigationStack {
        AffiliationsView()
          .toolbar {
            ToolbarItem(placement: .cancellationAction) {
              Button {
                router.presentsAffiliations = false
              } label: {
                DearbyToolbarLabel("닫기")
              }
            }
          }
      }
    }
    // 지난 활동 등록 요청이 반려됐다는 알림: 지난 활동 추가(내 등록 요청의 반려 사유)
    .sheet(isPresented: $router.presentsPastActivityAdd) {
      NavigationStack {
        PastActivityAddView()
          .toolbar {
            ToolbarItem(placement: .cancellationAction) {
              Button {
                router.presentsPastActivityAdd = false
              } label: {
                DearbyToolbarLabel("닫기")
              }
            }
          }
      }
    }
    // 소속 인증 메일의 링크로 앱이 열렸다: 보낸 상태가 이 기기에 있으면 시트가 이어서 인증한다
    .sheet(isPresented: $router.presentsAffiliationAdd) {
      if let userID = session.userID {
        AffiliationAddSheet(userID: userID, store: AffiliationStore())
      }
    }
    .environment(\.openLogin, openLogin)
    .environment(\.openCreateProfile, openCreateProfile)
    .environment(\.openQRExchange, openQRExchange)
    .environment(\.qrExchangeRequest, router.qrExchangeRequest)
    .environment(\.incomingExchange, router.incomingExchange)
    .environment(\.consumeIncomingExchange, consumeIncomingExchange)
    .sheet(item: $router.presentedDetail) { LinkedDetailSheet(detail: $0) }
    // 맞춤 대기열(홈 · 발견의 카드를 누르면). 환경 값을 모두 이어받도록 위의 `.environment` 뒤에 둔다
    .fullScreenCover(
      isPresented: Binding(get: { queue.isOpen }, set: { if !$0 { queue.close() } })
    ) {
      MatchQueueView(model: queue)
    }
    #if DEBUG
      // 가짜 상태: `DEARBY_FIXTURE_LINK=<주소>`로 받은 주소처럼 연다(시스템 확인 창 없이 링크 이동을 보려고)
      .task {
        if let link = DebugFixtures.value("LINK").flatMap(URL.init(string:)) {
          try? await Task.sleep(for: .seconds(1))
          router.open(link)
        }
      }
      // 가짜 상태: `DEARBY_FIXTURE_QUEUE_OPEN=intro|cards|end`로 맞춤 대기열을 그 단계로 바로 연다(누르지 않고 캡처하려고)
      .task {
        guard let step = DebugFixtures.value("QUEUE_OPEN") else { return }
        try? await Task.sleep(for: .seconds(2))
        await queue.loadIfNeeded(using: session)
        queue.open()
        if step != "intro" { queue.startCards() }
        if step == "end" { queue.position = MatchQueueModel.endID }
      }
    #endif
    // 유니버설 링크(웹 주소로 앱이 열림). 앱이 꺼져 있다가 링크로 켜졌을 때는 장면 대리자가 맡아 둔 주소를 여기서 받는다
    .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
      if let url = activity.webpageURL { router.open(url) }
    }
    // 웹에서 받아 둔 명함 옮기기(`/claim#<코드>`): 로그인 · 프로필 만들기를 거쳐 옮긴다
    .onChange(of: router.incomingClaim?.id, initial: true) {
      guard router.incomingClaim != nil else { return }
      let coordinator =
        claims ?? GuestClaimCoordinator(router: router, session: session, profile: profile)
      claims = coordinator
      coordinator.start(openLogin: openLogin)
    }
    .environment(\.claimNotice, router.claimNotice)
    .onChange(of: links.pending, initial: true) { _, url in
      guard let url else { return }
      links.pending = nil
      router.open(url)
    }
    // 앱 아이콘 바로가기(길게 누르기 › QR 교환). 앱이 꺼져 있다가 바로가기로 켜졌을 때도 여기서 받는다
    .onChange(of: quickActions.pending, initial: true) { _, action in
      guard let action else { return }
      quickActions.pending = nil
      switch action {
      case .qrExchange: openQRExchange()
      }
    }
    .onChange(of: router.isLoginSheetPresented) { _, presented in
      if presented { isLoginSheetOnScreen = true }
    }
    // 앱 링크가 탭을 직접 고른 경우에도 같은 규칙을 적용한다
    .onChange(of: router.selectedTab) { previous, tab in
      if requiresLogin(tab), session.userID == nil {
        router.selectedTab = previous
        select(tab)
      }
    }
    .onChange(of: session.userID) { previous, current in
      queue.reset()
      Task { await sessionChanged(from: previous, to: current) }
    }
    // 시스템 알림을 눌렀다: 읽음으로 하고 열 곳으로 간다(앱이 꺼져 있다가 알림으로 켜졌을 때도 여기서 받는다)
    .onChange(of: push.pendingTap, initial: true) { _, payload in
      guard let payload else { return }
      push.pendingTap = nil
      openNotification(payload)
    }
    // 저장된 세션으로 시작했으면 프로필을 물어 둔다(만들기 시트는 띄우지 않는다). 권한이 있으면 푸시 토큰을 올린다
    .task {
      await push.attach(session)
      await profile.load()
    }
  }

  /// 로그인이 필요한 탭(QR · 연락처 · 내 프로필)을 로그아웃 상태에서 누르면 탭을 옮기지 않고 그 자리에서 로그인 시트를 올린다
  private var tabSelection: Binding<AppTab> {
    Binding(get: { router.selectedTab }, set: select)
  }

  private func select(_ tab: AppTab) {
    let router = router
    // 이미 고른 탭을 다시 누르면 맨 위로(iOS 탭 막대 관례)
    if router.selectedTab == tab { return ScrollToTop.perform() }
    if requiresLogin(tab) {
      openLogin { router.selectedTab = tab }
    } else {
      router.selectedTab = tab
    }
  }

  private func requiresLogin(_ tab: AppTab) -> Bool {
    tab == .qr || tab == .contacts || tab == .profile
  }

  private var openLogin: LoginAction {
    let router = router
    let session = session
    return LoginAction { next in
      if let next, session.userID != nil {
        next()
      } else {
        router.afterLogin = next
        router.isLoginSheetPresented = true
      }
    }
  }

  /// QR 교환(앱 아이콘 바로가기): QR 탭의 첫 화면에서 내 QR을 보인다. 로그아웃 상태면 로그인한 뒤에 간다
  private var openQRExchange: PresentAction {
    let router = router
    let openLogin = openLogin
    return PresentAction {
      openLogin {
        router.selectedTab = .qr
        router.qrExchangeRequest += 1
      }
    }
  }

  private var consumeIncomingExchange: PresentAction {
    let router = router
    return PresentAction { router.incomingExchange = nil }
  }

  private var openCreateProfile: PresentAction {
    let router = router
    return PresentAction { router.isCreateProfileSheetPresented = true }
  }

  private func sessionChanged(from previous: String?, to current: String?) async {
    profile.reset()
    projects.reset()
    cards.reset()
    notifications.reset()
    await push.attach(session)
    guard current != nil else {
      router.isCreateProfileSheetPresented = false
      loginProfileChecked = false
      router.afterLogin = nil
      blocks.reset()
      // 로그아웃 · 탈퇴로 내 프로필 탭의 설정 화면들이 닫히면 로그인 안내 대신 홈으로 간다
      if router.selectedTab == .profile { router.selectedTab = .home }
      return
    }
    await profile.load()
    // 로그인 직후(로그아웃 → 로그인)에만. 앱을 다시 열어 이어진 세션은 만들기 시트를 띄우지 않는다(내 프로필 탭의 버튼으로 연다)
    guard previous == nil, session.userID == current else { return }
    loginProfileChecked = true
    finishLogin()
  }

  private func loginSheetDismissed() {
    isLoginSheetOnScreen = false
    finishLogin()
  }

  /// 로그인 뒤 할 일: 로그인 시트가 다 닫히고 프로필 확인도 끝난 뒤(어느 쪽이 먼저든) 한 번 한다.
  /// 프로필이 없으면 만들기 시트를 먼저 띄우고 맡긴 동작은 그 시트가 닫힌 뒤에 한다(시트 · 전체 화면이 겹쳐 뜨지 않게).
  /// 로그인하지 않고 닫았으면 맡긴 동작을 버린다
  private func finishLogin() {
    guard !isLoginSheetOnScreen else { return }
    guard session.userID != nil else {
      router.afterLogin = nil
      return
    }
    guard loginProfileChecked else { return }
    loginProfileChecked = false
    if profile.status == .missing {
      router.isCreateProfileSheetPresented = true
    } else {
      continueAfterLogin()
    }
  }

  /// 시스템 알림(푸시)을 눌렀을 때 열 곳(서버 notification.md "종류"). 알림 목록의 줄과 같은 규칙이고, 활동은 링크처럼 시트로 연다
  private func openNotification(_ payload: PushPayload) {
    if let id = payload.notificationID {
      Task { await notifications.markRead(id: id, using: session) }
    }
    // 선발 결과 묻기의 통과 · 탈락 행동: 그 단계에 본인 기록을 남기고 활동 상세를 연다
    if let kind = payload.action, kind == "PASSED" || kind == "FAILED",
      let activityID = payload.activityID, let scheduleID = payload.data["scheduleId"]
    {
      let session = session
      let optionID = StageQuestion(type: payload.type, data: payload.data)?.optionID(for: kind)
      Task {
        try? await StageRecords.answer(
          activityID: activityID, scheduleID: scheduleID, kind: kind, optionID: optionID,
          using: session)
      }
    }
    switch payload.target {
    case .activity(let id): router.presentedDetail = .activity(id)
    case .assignment(let id, let assignmentID):
      router.presentedDetail = .assignment(activityID: id, assignmentID: assignmentID)
    case .receivedCard(let id): router.openReceived(id: id)
    case .profile(let handle): router.openProfile(handle: handle)
    case .qr: router.selectedTab = .qr
    case .organization(let id): router.presentedDetail = .organization(id)
    case .clubRequests: router.presentsAffiliations = true
    case .pastActivityRequests: router.presentsPastActivityAdd = true
    case .none: break
    }
  }

  /// 로그인 시트를 올릴 때 맡긴 동작을 한 번 한다. 로그인하지 않았으면 버린다
  private func continueAfterLogin() {
    let next = router.afterLogin
    router.afterLogin = nil
    if session.userID != nil { next?() }
  }
}

#Preview("라이트") {
  let session = SessionStore()
  RootView()
    .environment(AppRouter())
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(ProjectsStore(session: session))
    .environment(CardsStore(session: session))
    .environment(ReceivedCardsStore())
    .environment(NotificationsStore())
    .environment(BlocksStore())
    .environment(TodayTimetableStore())
}

#Preview("다크") {
  let session = SessionStore()
  RootView()
    .environment(AppRouter())
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(ProjectsStore(session: session))
    .environment(CardsStore(session: session))
    .environment(ReceivedCardsStore())
    .environment(NotificationsStore())
    .environment(BlocksStore())
    .environment(TodayTimetableStore())
    .preferredColorScheme(.dark)
}

/// 링크로 연 상세 화면(활동 · 프로그램 · 조직)을 시트로 띄운다. 그 안에서 이어지는 상세는 시트의 `NavigationStack`에 push된다
private struct LinkedDetailSheet: View {
  let detail: LinkedDetail
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Group {
        switch detail {
        case .activity(let id): ActivityDetailView(destination: ActivityDestination(id: id))
        case .timetable(let id):
          // 잠금 화면의 진행 중 표시를 눌렀다: 그 활동의 오늘 "내 일정"
          ActivityTimetableView(
            destination: ActivityTimetableDestination(
              activityID: id, startsWithAll: false, opensToday: true))
        case .assignment(let id, let assignmentID):
          ActivityDetailView(destination: ActivityDestination(id: id, assignmentID: assignmentID))
        case .program(let id): ProgramDetailView(destination: ProgramDestination(id: id))
        case .organization(let id):
          OrganizationDetailView(destination: OrganizationDestination(id: id))
        }
      }
      .dearbyDetailDestinations()
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
      }
    }
    .font(.dearby(.bodyLarge))
  }
}
