import SwiftUI

/// 내 프로필 탭의 루트(시안 ㉗-a): 프로필 머리(이름 · 핸들 · 직업 · 소개 · 가입 시기 · 연락처 · SNS 로고 줄) → 이메일 · 전화 →
/// 프로젝트. 우상단 `수정`은 프로필 수정, 톱니는 설정(로그아웃 포함)으로 간다. 로그아웃 상태면 로그인, 프로필이 아직 없으면 프로필 만들기, 불러오지 못했으면 다시 불러오기를 보인다.
/// 아래로 당겨 프로필과 프로젝트를 다시 불러온다. 활동 · 팔로우 분할 전환(서버 API 없음)은 뒤 이슈가 더한다.
struct MyProfileView: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openCreateProfile) private var openCreateProfile
  @State private var toast: ToastMessage?

  var body: some View {
    NavigationStack {
      Group {
        if session.userID == nil {
          ContentUnavailableView {
            Label("로그인이 필요해요", systemImage: "person.crop.circle")
          } actions: {
            Button("로그인") { openLogin() }
              .buttonStyle(.borderedProminent)
          }
        } else {
          signedInList
        }
      }
      .navigationTitle("내 프로필")
      .navigationBarTitleDisplayMode(.inline)
      .dearbyToast($toast)
      .toolbar {
        if session.userID != nil {
          // 화면 액션(수정)은 늘 같은 자리인 설정 왼쪽에 따로 묶는다(시안 ㉗-a)
          if profile.status.isLoaded {
            ToolbarItem(placement: .topBarTrailing) {
              NavigationLink {
                ProfileEditView()
              } label: {
                Text("수정")
              }
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
          }
          ToolbarItem(placement: .topBarTrailing) {
            NavigationLink {
              SettingsView()
            } label: {
              Image(systemName: "gearshape")
            }
            .accessibilityLabel("설정")
          }
        }
      }
      // 로그아웃하면 `load`가 목록을 비운다. 상세에서 돌아올 때도 다시 불러오지만 보이던 목록은 그대로 둔다
      .task(id: session.userID) { await projects.load() }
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
          .buttonStyle(.borderedProminent)
      }
      .background(Color(.screenBackground))
    case .failed:
      ContentUnavailableView {
        Label("프로필을 불러오지 못했어요", systemImage: "person.crop.circle")
      } actions: {
        Button("다시 불러오기") { Task { await profile.load() } }
          .buttonStyle(.borderedProminent)
      }
      .background(Color(.screenBackground))
    default:
      EmptyView()
    }
  }

  private var signedInList: some View {
    List {
      switch profile.status {
      case .loaded(let me):
        ProfileHeaderSection(profile: me, joinedAt: me.joinedAt)
        ProfileContactSection(rows: ProfileLinks.contactRows(me.contacts), toast: $toast)
        ProjectListSection(status: projects.status) { Task { await projects.load() } }
      case .missing, .failed:
        EmptyView()
      case .unknown, .loading:
        Section {
          ProgressView()
            .frame(maxWidth: .infinity)
        }
      }
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .overlay { profileStateOverlay }
    .background(Color(.screenBackground))
    .refreshable {
      await profile.load()
      await projects.load()
    }
  }
}

#Preview {
  let session = SessionStore()
  MyProfileView()
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(ProjectsStore(session: session))
}
