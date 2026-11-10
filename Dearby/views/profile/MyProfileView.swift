import SwiftUI

/// 내 프로필 탭의 루트. 프로필 화면은 뒤 이슈가 채우고, 지금은 로그인 상태만 보인다:
/// 로그아웃 상태면 로그인, 로그인 상태면 이름 · 핸들(없으면 프로필 만들기)과 로그아웃.
struct MyProfileView: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openCreateProfile) private var openCreateProfile

  var body: some View {
    NavigationStack {
      List {
        if session.userID == nil {
          Button("로그인") { openLogin() }
        } else {
          Section { profileRow }
          Section {
            Button("로그아웃") { session.signOut() }
          }
        }
      }
      .font(.dearby(.body))
      .navigationTitle("내 프로필")
      .navigationBarTitleDisplayMode(.inline)
    }
  }

  @ViewBuilder private var profileRow: some View {
    switch profile.status {
    case .loaded(let myProfile):
      VStack(alignment: .leading, spacing: 2) {
        Text(myProfile.name).font(.dearby(.headline))
        Text("@\(myProfile.handle)")
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
      }
      .accessibilityElement(children: .combine)
    case .missing:
      Button("프로필 만들기") { openCreateProfile() }
    case .failed:
      Button("다시 불러오기") { Task { await profile.load() } }
    case .unknown, .loading:
      ProgressView()
    }
  }
}

#Preview {
  let session = SessionStore()
  MyProfileView()
    .environment(session)
    .environment(MyProfileStore(session: session))
}
