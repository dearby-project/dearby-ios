#if DEBUG
  import SwiftUI

  /// 가짜 상태(`DebugFixtures`)로 안쪽 화면 하나를 바로 띄운다: `DEARBY_FIXTURE_SCREEN=<이름>`.
  /// 시뮬레이터에서 누르지 않고 화면을 캡처하려는 것이고 Debug 빌드에만 들어간다
  enum DebugScreen: String {
    case received, receivedBare, receivedLong
    case myCards, editCard, newCard
    /// 내 프로필의 찜한 활동(`DEARBY_FIXTURE_BOOKMARKS=empty|fail`)
    case bookmarkedActivities
    /// 지역으로 찾기 목록(`DEARBY_FIXTURE_REGION=province|online|nearby`, 내 주변은 위치를 묻는다)
    case regionFilter
    case profileEdit, settings
    case openActivities
    /// 일정 달력(월 보기). 개발 부트캠프 일정 + 과제 마감 + 쉬는 날. `DEARBY_FIXTURE_TIMELINE=confirmed`가 바뀐 일정 · 보강을 포함한다
    case scheduleCalendar
    /// 내 활동 참여 이력(`DEARBY_FIXTURE_MINE=home`이면 여러 상태의 행)
    case myActivityHistory
    /// 프로그램(시리즈) 화면: SW 마에스트로(이 시리즈와 관련된 활동이 있다)
    case program
    /// 조직 화면(삼성전자 모양, 팔로우 줄 확인용). `DEARBY_FIXTURE_FOLLOW=on|anon`
    case organization
    /// 설정 › 팔로우한 곳(`DEARBY_FIXTURE_FOLLOWS=empty`면 빈 모습)
    case followedPlaces
    /// 활동 상세의 관련 활동 · 이 활동과 관련된 활동 묶음만(스크롤 없이 보려고 따로 띄운다)
    case related
    /// 모집 예정인 활동의 상세(열리면 알림). `DEARBY_FIXTURE_ALERT=on`이면 알림을 건 모습
    case activityUpcoming
    case activityOpen
    case cardPicker, activityPicker, memo
    /// 알림 목록 · 설정 › 알림(`DEARBY_FIXTURE_PUSH=denied`면 권한이 꺼진 모습)
    case notifications, notificationSettings
    /// 활동 상세의 선발 과정 · 일정 묶음만(`DEARBY_FIXTURE_TIMELINE`, 펼치려면 `DEARBY_FIXTURE_EXPAND=1`). 머리 아래라 스크롤 없이 보려고 따로 띄운다
    case activityTimeline, trackSheet
    case calendarFeed
    /// `파일로 받기` 줄만(받을 수 있는 줄과 확정 전이라 꺼진 줄. `DEARBY_FIXTURE_FILE=open`이면 미리 보기를 연 모습)
    case calendarFile
    /// 시간표: 전체(`timetableAll`, `DEARBY_FIXTURE_LAYOUT`은 쓰지 않고 호스트 기본 격자) · 내 일정(`timetable`) · 내 시간표 주간(`myTimetable`)
    case timetable, timetableAll, myTimetable
    /// 개발 부트캠프의 시간표(바뀐 일정 · 쉬는 날 줄이 있다. `DEARBY_FIXTURE_CHANGES=open`이면 그 목록 시트를 연 모습)
    case timetableChanges
    /// 수료 묶음과 내 활동 행(`DEARBY_FIXTURE_MINE=completed`면 본인이 수료를 기록한 모습)
    case completion
    /// 챕터와 과제 묶음 · 과제 시트(`DEARBY_FIXTURE_ASSIGNMENT=as-4`처럼 과제 id, 기본은 아직 안 낸 과제)
    case curriculum, assignment
    case givenCards
    /// 설정 › 소속(`DEARBY_FIXTURE_AFFILIATION=add|club`이면 소속 추가 · 동아리 요청 시트를 연 모습)
    case affiliations
    /// 조직 화면의 `이 조직에 등록된 활동`(가짜 조직 요약으로 연다)
    case organizationRegistered
    /// 참가자 목록(`DEARBY_FIXTURE_SHARE=off|closed|empty`)
    case participants
    /// 설정 › 차단한 사람(`DEARBY_FIXTURE_BLOCKS=empty`면 빈 목록). 받은 명함 상세의 차단하기 확인은 `received` + `DEARBY_FIXTURE_BLOCK=confirm`
    case blockedUsers
    /// 앱 참여 신청 시트(트랙 · 지원서). `DEARBY_FIXTURE_TRACKS=capacity`면 트랙 묶음이 있고 `DEARBY_FIXTURE_TRACKFULL=t-seoul`이면 그 트랙이 찬 모습.
    /// 막대는 `activityOpen` + `DEARBY_FIXTURE_JOIN=approval`(+ `DEARBY_FIXTURE_APPLICATION=pending|approved|rejected`)
    case applySheet
    /// 내 지원서 시트(`DEARBY_FIXTURE_APPLICATION=pending`)
    case myApplication
    /// 팀: 활동 상세의 `팀` 묶음만(`teamSection`) · 팀 화면(`team`) · 팀 찾기(`teamFind`).
    /// `DEARBY_FIXTURE_TEAM=leader|member|applied|formation`, `DEARBY_FIXTURE_TEAMINVITE=1`(받은 초대)
    case teamSection, team, teamFind
    /// 지난 활동 추가(`DEARBY_FIXTURE_PAST=records`, 검색어는 `DEARBY_FIXTURE_PASTQUERY=SSAFY`) · 그 안의 `목록에 없는 활동 추가` 시트
    /// (`DEARBY_FIXTURE_PASTFORM=edit`이면 반려된 개인 기록을 고치는 모습)
    case pastActivityAdd, pastActivityForm
    /// 내 프로필 활동 탭의 두 섹션만(`DEARBY_FIXTURE_PAST=records`, 스크롤 없이 보려고 따로 띄운다)
    case profileActivities
  }

  nonisolated private struct TimelineFixtureList: Decodable {
    let items: [Activity]
  }

  /// 내 프로필 활동 탭의 섹션만
  private struct ProfileActivitiesPreview: View {
    @Environment(SessionStore.self) private var session
    @State private var store = MyActivitiesStore(query: .profile)

    var body: some View {
      NavigationStack {
        List {
          ProfileActivitiesSections(
            status: store.status, items: store.entries, failureMessage: nil,
            onEditPersonal: { _ in }
          ) {}
          .dearbyRowSurface()
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(.screenBackground))
        .dearbyLeadingTitle("내 프로필")
        .dearbyDetailDestinations()
      }
      .task { await store.load(using: session) }
    }
  }

  /// 챕터와 과제 묶음만(머리 아래라 스크롤 없이 보려고 따로 띄운다)
  private struct CurriculumPreview: View {
    let showsSheet: Bool
    @Environment(SessionStore.self) private var session
    @State private var store = CurriculumStore(activityID: DebugFixtures.curriculumActivityID)
    @State private var opened: ActivityAssignment?

    var body: some View {
      NavigationStack {
        List {
          if store.isLoaded {
            CurriculumSection(store: store, schedules: []) { opened = $0 }
              .dearbyRowSurface()
          }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(.screenBackground))
        .dearbyLeadingTitle("활동")
      }
      .task {
        await store.load(using: session)
        if showsSheet {
          opened = store.assignment(DebugFixtures.value("ASSIGNMENT") ?? "as-5")
        }
      }
      .sheet(item: $opened) {
        AssignmentSheet(assignment: $0, chapterName: "3주차 · 트랜잭션", store: store, session: session)
      }
    }
  }

  /// 앱 참여 신청 시트 · 내 지원서 시트(가짜 활동 첫 줄을 상세 가게에서 읽어 정원 · 구분 덮어쓰기를 받는다)
  private struct JoinPreview: View {
    let showsApplication: Bool
    @Environment(SessionStore.self) private var session
    @State private var store = ActivityDetailStore(id: "ac000000-0000-4000-8000-000000000001")
    @State private var join = JoinModel(activityID: "ac000000-0000-4000-8000-000000000001")
    @State private var isLoaded = false

    var body: some View {
      Group {
        if isLoaded, case .loaded(let activity) = store.status {
          if showsApplication {
            MyApplicationSheet(
              activity: activity, application: join.application, chosen: [],
              canRevise: true, canChangeTracks: true
            ) { _ in }
          } else {
            ApplySheet(
              activity: activity, purpose: .apply, model: join, chosen: [], answers: []
            ) { trackIDs, answers in
              await join.apply(trackIDs: trackIDs, answers: answers, using: session) != nil
            }
          }
        } else {
          Color(.screenBackground)
        }
      }
      .task {
        await store.load(using: session)
        await join.loadQuestions(using: session)
        await join.loadApplication(using: session)
        if DebugFixtures.value("TRY") == "1" {
          _ = await join.apply(trackIDs: ["t-seoul", "t-ai"], answers: [], using: session)
        }
        isLoaded = true
      }
    }
  }

  /// 팀 화면들(가짜 활동 첫 줄을 상세 가게에서 읽는다)
  private struct TeamPreview: View {
    let screen: DebugScreen
    @Environment(SessionStore.self) private var session
    @State private var store = ActivityDetailStore(id: "ac000000-0000-4000-8000-000000000001")
    @State private var teams = TeamStore(activityID: "ac000000-0000-4000-8000-000000000001")
    @State private var join = JoinModel(activityID: "ac000000-0000-4000-8000-000000000001")
    @State private var saving = ActivitySaveModel(
      activityID: "ac000000-0000-4000-8000-000000000001")
    @State private var toast: ToastMessage?

    var body: some View {
      NavigationStack {
        if case .loaded(let activity) = store.status {
          switch screen {
          case .team:
            TeamView(activity: activity, store: teams, join: join, saving: saving)
          case .teamFind:
            TeamFindView(store: teams)
          default:
            List {
              TeamSection(
                activity: activity, store: teams, join: join, saving: saving,
                isParticipant: DebugFixtures.value("TEAM") == "formation", toast: $toast
              )
              .dearbyRowSurface()
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(.screenBackground))
            .dearbyLeadingTitle("활동")
          }
        }
      }
      .task {
        await store.load(using: session)
        await teams.load(using: session)
        await saving.load(using: session)
      }
    }
  }

  /// 관련 활동 묶음만(가짜 활동 첫 줄)
  private struct RelatedPreview: View {
    @Environment(SessionStore.self) private var session
    @State private var relating = RelatingActivitiesStore.activity(
      "ac000000-0000-4000-8000-000000000001")

    var body: some View {
      let activity = DebugFixtures.decode(DebugFixtures.discoverLines, as: TimelineFixtureList.self)
        .items[0]
      NavigationStack {
        List {
          Group {
            if let related = activity.related { RelatedActivitySection(related: related) }
            RelatingActivitiesSection(title: "이 활동과 이어진 활동", items: relating.items)
          }
          .dearbyRowSurface()
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(.screenBackground))
        .dearbyLeadingTitle("활동")
      }
      .task { await relating.load(using: session) }
    }
  }

  struct DebugScreenView: View {
    let screen: DebugScreen

    @Environment(SessionStore.self) private var session
    @Environment(MyProfileStore.self) private var profile
    @Environment(CardsStore.self) private var cards
    @State private var received = ReceivedCardsStore()
    @AppStorage(ThemeMode.storageKey) private var themeMode = ThemeMode.system

    private var receivedList: [ReceivedCard] {
      DebugFixtures.decode(DebugFixtures.receivedCards, as: ReceivedCardList.self).items
    }

    private var cardList: [ProfileCard] {
      DebugFixtures.decode(DebugFixtures.cards, as: ProfileCardList.self).items
    }

    var body: some View {
      content
        .font(.dearby(.bodyLarge))
        .preferredColorScheme(themeMode.colorScheme)
        .task {
          await profile.load()
          await cards.load()
        }
    }

    @ViewBuilder
    private var content: some View {
      switch screen {
      case .received: detail(receivedList[0])
      case .receivedBare: detail(receivedList[1])
      case .receivedLong: detail(receivedList[2])
      case .myCards: NavigationStack { MyCardsView() }
      case .editCard: NavigationStack { CardEditView(original: cardList[1]) }
      case .newCard: NavigationStack { CardEditView(original: nil) }
      case .profileEdit: NavigationStack { ProfileEditView() }
      case .settings: NavigationStack { SettingsView() }
      case .activityTimeline: timelineSections
      case .scheduleCalendar:
        if let timeline = fixtureTimeline {
          NavigationStack {
            // 활동 상세의 일정 카드 안과 같은 모양(달력만)
            ScrollView {
              DearbySectionCard(title: "일정") {
                ActivityMonthCalendarView(
                  activityName: "개발 부트캠프 14기", schedules: timeline.schedules,
                  assignments: DebugFixtures.decode(
                    DebugFixtures.assignments, as: ActivityAssignmentList.self
                  ).items,
                  holidays: DebugFixtures.holidays(activityID: DebugFixtures.bootcampActivityID))
              }
              .padding(16)
            }
            .dearbyLeadingTitle("달력")
          }
        }
      case .calendarFeed: NavigationStack { CalendarSubscriptionView() }
      case .calendarFile:
        NavigationStack {
          DearbyTileGrid {
            CalendarFileTile(
              activityID: DebugFixtures.bootcampActivityID, activityName: "개발 부트캠프 14기",
              trackIDs: [], locked: false)
            CalendarFileTile(
              activityID: DebugFixtures.bootcampActivityID, activityName: "개발 부트캠프 14기",
              trackIDs: [], locked: true)
          }
          .padding(DearbyMetrics.screenHorizontal)
          .dearbyLeadingTitle("활동")
        }
      case .timetable, .timetableAll:
        NavigationStack {
          ActivityTimetableView(
            destination: ActivityTimetableDestination(
              activityID: DebugFixtures.timetableActivityID,
              startsWithAll: screen == .timetableAll ? true : nil))
        }
      case .timetableChanges:
        NavigationStack {
          ActivityTimetableView(
            destination: ActivityTimetableDestination(
              activityID: DebugFixtures.bootcampActivityID, startsWithAll: true))
        }
      case .myTimetable: NavigationStack { MyTimetableView().dearbyDetailDestinations() }
      case .completion: completionPreview
      case .givenCards: NavigationStack { GivenCardsView() }
      case .affiliations: NavigationStack { AffiliationsView() }
      case .organizationRegistered:
        NavigationStack {
          OrganizationDetailView(
            destination: OrganizationDestination(
              DebugFixtures.decode(DebugFixtures.affiliations, as: MyAffiliations.self)
                .verified[0].organization)
          )
          .dearbyDetailDestinations()
        }
      case .participants:
        NavigationStack {
          ParticipantListView(
            destination: ParticipantListDestination(
              activityID: "ac000000-0000-4000-8000-000000000001", selfRecorded: true))
        }
      case .blockedUsers: NavigationStack { BlockedUsersView() }
      case .regionFilter:
        let store = RegionStore()
        NavigationStack {
          RegionFilterView(
            initial: DebugFixtures.value("REGION") == "online"
              ? .online : DebugFixtures.value("REGION") == "nearby" ? .nearby : .province("서울"),
            regions: store
          )
          .dearbyDetailDestinations()
        }
      case .bookmarkedActivities:
        NavigationStack { BookmarkedActivitiesView().dearbyDetailDestinations() }
      case .applySheet, .myApplication: JoinPreview(showsApplication: screen == .myApplication)
      case .teamSection, .team, .teamFind: TeamPreview(screen: screen)
      case .pastActivityAdd: NavigationStack { PastActivityAddView() }
      case .profileActivities: ProfileActivitiesPreview()
      case .pastActivityForm:
        PastActivityFormSheet(
          original: DebugFixtures.value("PASTFORM") == "edit"
            ? DebugPastActivityFixtures.requests().first { $0.status == .rejected }?.record : nil)
      case .curriculum, .assignment: CurriculumPreview(showsSheet: screen == .assignment)
      case .trackSheet:
        if let timeline = fixtureTimeline {
          TrackChoiceSheet(choice: timeline.trackChoice) { _ in }
        }
      case .notifications: NavigationStack { NotificationsView().dearbyDetailDestinations() }
      case .notificationSettings: NavigationStack { NotificationSettingsView() }
      case .activityUpcoming: activityDetail(index: 4)
      case .activityOpen: activityDetail(index: 0)
      case .openActivities: NavigationStack { OpenActivitiesView().dearbyDetailDestinations() }
      case .myActivityHistory:
        NavigationStack { MyActivityHistoryView().dearbyDetailDestinations() }
      case .related: RelatedPreview()
      case .organization:
        NavigationStack {
          OrganizationDetailView(
            destination: OrganizationDestination(id: "0a000000-0000-4000-8000-000000000001")
          )
          .dearbyDetailDestinations()
        }
      case .followedPlaces: NavigationStack { FollowedPlacesView().dearbyDetailDestinations() }
      case .program:
        NavigationStack {
          ProgramDetailView(
            destination: ProgramDestination(id: "b0000000-0000-4000-8000-000000000004")
          )
          .dearbyDetailDestinations()
        }
      case .cardPicker:
        CardPickerSheet(selectedID: cardList[0].id, onPick: { _ in }, onManage: {})
      case .activityPicker:
        MetActivityPickerSheet(selectedID: nil) { _ in }
      case .memo:
        ReceivedCardMemoSheet(original: receivedList[0].memo) { _ in nil }
      }
    }

    private func activityDetail(index: Int) -> some View {
      let lines = DebugFixtures.decode(DebugFixtures.discoverLines, as: DiscoverPage.self).items
      return NavigationStack {
        ActivityDetailView(destination: ActivityDestination(lines[index].activity))
      }
    }

    private var fixtureTimeline: ActivityTimeline? {
      DebugFixtures.timeline(DebugFixtures.value("TIMELINE") ?? "selecting", trackIds: nil).map {
        DebugFixtures.decode($0, as: ActivityTimeline.self)
      }
    }

    @ViewBuilder
    private var timelineSections: some View {
      let activities = DebugFixtures.decode(
        DebugFixtures.discoverLines, as: TimelineFixtureList.self)
      if let timeline = fixtureTimeline {
        NavigationStack {
          List {
            ActivityTimelineSections(
              activity: activities.items[0], timeline: timeline,
              holidays: DebugFixtures.holidays(activityID: activities.items[0].id),
              today: CalendarDay.today(), now: .now
            ) {}
            .dearbyRowSurface()
            if let json = DebugFixtures.myActivity(activityID: activities.items[0].id) {
              StageRecordSection(
                schedules: StageRecords.recordable(
                  DebugFixtures.decode(json, as: MyActivity.self)),
                today: CalendarDay.today(), isBusy: false
              ) { _, _ in }
              .dearbyRowSurface()
            }
          }
          .listStyle(.plain)
          .scrollContentBackground(.hidden)
          .background(Color(.screenBackground))
          .dearbyLeadingTitle("활동")
        }
      }
    }

    @ViewBuilder
    private var completionPreview: some View {
      let activities = DebugFixtures.decode(
        DebugFixtures.discoverLines, as: TimelineFixtureList.self)
      if let json = DebugFixtures.myActivity(activityID: activities.items[0].id) {
        let mine = DebugFixtures.decode(json, as: MyActivity.self)
        NavigationStack {
          List {
            Section { MyActivityRow(item: mine).listRowInsets(.dearbyRow) }
            CompletionSection(completion: mine.completion, canRecord: true, isBusy: false) { _ in }
            CompletionSection(completion: nil, canRecord: true, isBusy: false) { _ in }
          }
          .dearbyRowSurface()
          .listStyle(.plain)
          .scrollContentBackground(.hidden)
          .background(Color(.screenBackground))
          .dearbyLeadingTitle("활동")
        }
      }
    }

    private func detail(_ card: ReceivedCard) -> some View {
      NavigationStack {
        ReceivedCardDetailView(id: card.id, initial: card, store: received)
      }
    }
  }
#endif
