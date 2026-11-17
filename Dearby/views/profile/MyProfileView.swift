import SwiftUI

/// 내 프로필 탭의 루트(시안 ㉗-a): 프로필 머리(이름 · 핸들 · 직업 · 소개 · 가입 시기 · 연락처 · SNS 로고 줄) → 이메일 · 전화 →
/// `내 명함` 줄(명함 관리) → 분할 전환 `활동 | 프로젝트`(처음은 활동: 참여 중 · 지난 활동 섹션, 서버 `GET /v1/profiles/me/activities`). 우상단 연필은 프로필 수정, 톱니는 설정(로그아웃 포함), 종은 알림으로 간다(한 유리 알약). 로그아웃 상태면 로그인, 프로필이 아직 없으면 프로필 만들기, 불러오지 못했으면 다시 불러오기를 보인다.
/// 아래로 당겨 프로필 · 활동 · 프로젝트를 다시 불러온다. 분할 전환의 `팔로우`는 서버 API가 생기면 더한다(#23).
struct MyProfileView: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(NotificationsStore.self) private var notifications
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openCreateProfile) private var openCreateProfile
  @State private var toast: ToastMessage?
  @State private var activities = MyActivitiesStore(query: .profile)
  @State private var tab = ProfileTab.activities
  /// 고치는 개인 기록(지난 활동 추가에서 직접 적은 것)
  @State private var editingPast: PersonalRecordValue?

  /// 분할 전환. `팔로우`는 서버 API가 생기면 가운데에 더한다(#23)
  private enum ProfileTab: String, CaseIterable {
    case activities = "활동"
    case projects = "프로젝트"
  }

  var body: some View {
    NavigationStack {
      Group {
        if session.userID == nil {
          ContentUnavailableView {
            Label("로그인이 필요해요", systemImage: "person.crop.circle")
          } actions: {
            Button("로그인") { openLogin() }
              .buttonStyle(.dearby())
          }
        } else {
          signedInList
        }
      }
      .dearbyLeadingTitle("내 프로필")
      .dearbyToast($toast)
      .sheet(
        item: $editingPast, onDismiss: { Task { await activities.load(using: session) } }
      ) { PastActivityFormSheet(original: $0) }
      // 활동 탭의 행이 활동 상세로 가고, 거기서 프로그램 · 조직 화면으로 이어진다
      .dearbyDetailDestinations()
      .dearbyCardDestinations()
      .navigationDestination(for: BookmarkedActivitiesDestination.self) { _ in
        BookmarkedActivitiesView()
      }
      .navigationDestination(for: NotificationsDestination.self) { _ in NotificationsView() }
      // 연필(수정) · 톱니(설정) · 종(알림)이 유리 알약 하나에 묶인다(시안 ㉗-a)
      .toolbar {
        if session.userID != nil {
          ToolbarItemGroup(placement: .topBarTrailing) {
            if profile.status.isLoaded {
              NavigationLink {
                ProfileEditView()
              } label: {
                Image(systemName: "pencil")
              }
              .accessibilityLabel("프로필 수정")
            }
            NavigationLink {
              SettingsView()
            } label: {
              Image(systemName: "gearshape")
            }
            .accessibilityLabel("설정")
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
      // 로그아웃하면 `load`가 목록을 비운다. 상세에서 돌아올 때도 다시 불러오지만 보이던 목록은 그대로 둔다
      .task(id: session.userID) {
        async let activitiesLoaded = activities.load(using: session)
        await projects.load()
        _ = await activitiesLoaded
      }
    }
  }

  /// 프로필이 없거나 못 받았으면 목록 대신 화면 전체가 그 상태다
  @ViewBuilder
  private var profileStateOverlay: some View {
    switch profile.status {
    case .missing:
      ContentUnavailableView {
        Label("아직 프로필이 없어요", systemImage: "person.crop.circle")
      } actions: {
        Button("프로필 만들기") { openCreateProfile() }
          .buttonStyle(.dearby())
      }
      .background(Color(.screenBackground))
    case .failed:
      ContentUnavailableView {
        Label("프로필을 불러오지 못했어요", systemImage: "person.crop.circle")
      } actions: {
        Button("다시 불러오기") { Task { await profile.load() } }
          .buttonStyle(.dearby())
      }
      .background(Color(.screenBackground))
    default:
      EmptyView()
    }
  }

  private var signedInList: some View {
    List {
      Group {
        switch profile.status {
        case .loaded(let me):
          ProfileHeaderSection(profile: me, joinedAt: me.joinedAt)
          ProfileContactSection(rows: ProfileLinks.contactRows(me.contacts), toast: $toast)
          // 내 명함 관리(QR 탭 오른쪽 위의 "내 명함"과 같은 화면, 계약 02 "QR 교환")
          Section {
            NavigationLink(value: CardsRoute.myCards) {
              // 위 이메일 · 전화 줄과 같은 아이콘 열
              Label {
                Text("내 명함").dearbyText(.body)
              } icon: {
                Image(systemName: "person.crop.rectangle")
                  .foregroundStyle(Color.accentColor)
              }
            }
          }
          // 찜한 활동을 다시 보는 곳(계약 02: 찜과 관심 있어요는 북마크 "찜" 하나)
          Section {
            NavigationLink(value: BookmarkedActivitiesDestination()) {
              Label {
                Text("찜한 활동").dearbyText(.body)
              } icon: {
                Image(systemName: "bookmark")
                  .foregroundStyle(Color.accentColor)
              }
            }
          }
          Section {
            DearbySegmentedControl(values: ProfileTab.allCases, selection: $tab) {
              Text($0.rawValue)
            }
          }
          .listRowSeparator(.hidden)
          switch tab {
          case .activities:
            ProfileActivitiesSections(
              status: activities.status, items: activities.entries,
              failureMessage: activities.failureMessage,
              onEditPersonal: { editingPast = $0 }
            ) { Task { await activities.load(using: session) } }
          case .projects:
            ProjectListSection(status: projects.status) { Task { await projects.load() } }
          }
        case .missing, .failed:
          EmptyView()
        case .unknown, .loading:
          Section {
            ProgressView()
              .frame(maxWidth: .infinity)
          }
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .overlay { profileStateOverlay }
    .background(Color(.screenBackground))
    .refreshable {
      async let activitiesLoaded = activities.load(using: session)
      await profile.load()
      await projects.load()
      _ = await activitiesLoaded
    }
  }
}

#Preview {
  let session = SessionStore()
  MyProfileView()
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(ProjectsStore(session: session))
    .environment(CardsStore(session: session))
    .environment(ReceivedCardsStore())
}
