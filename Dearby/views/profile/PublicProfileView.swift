import SwiftUI

/// 다른 사람의 교환 전 프로필(시안 ㉗-i): 주인이 공개로 켠 항목만. 이름 · @핸들은 늘 보이고 직업 · 소개 · 소셜 링크 · 링크 · 연락처는 켠 것만 보인다.
/// 가입 시기와 프로젝트는 오지 않는다. 로그인하지 않아도 보이고 토큰 없이 부른다.
/// 교환 요청 버튼은 명함 교환 이슈가 더한다. 이 화면은 `NavigationStack` 안에 push하거나 `PublicProfileSheet`로 띄운다
struct PublicProfileView: View {
  @Environment(SessionStore.self) private var session
  @State private var store: PublicProfileStore
  @State private var toast: ToastMessage?

  init(handle: String) {
    _store = State(initialValue: PublicProfileStore(handle: handle))
  }

  /// 없는 프로필이나 못 받은 프로필은 목록 대신 화면 전체가 그 상태다
  @ViewBuilder
  private var stateOverlay: some View {
    switch store.status {
    case .notFound:
      ContentUnavailableView("찾을 수 없는 프로필이에요", systemImage: "questionmark.folder")
        .background(Color(.screenBackground))
    case .failed:
      ContentUnavailableView {
        Label("프로필을 불러오지 못했어요", systemImage: "person.crop.circle")
      } actions: {
        Button("다시 불러오기") { Task { await store.load(using: session) } }
          .buttonStyle(.dearby())
      }
      .background(Color(.screenBackground))
    default:
      EmptyView()
    }
  }

  var body: some View {
    List {
      Group {
        switch store.status {
        case .loaded(let profile):
          ProfileHeaderSection(profile: profile)
          ProfileContactSection(rows: ProfileLinks.contactRows(profile.contacts), toast: $toast)
        case .notFound, .failed:
          EmptyView()
        case .loading:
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
    .overlay { stateOverlay }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("프로필")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .refreshable { await store.load(using: session) }
    .task { await store.load(using: session) }
  }
}

/// 다른 사람 프로필을 시트로 띄운다(`AppRouter.openProfile(handle:)`가 루트에서 연다)
struct PublicProfileSheet: View {
  let handle: String
  @Environment(\.dismiss) private var dismiss
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  var body: some View {
    NavigationStack {
      PublicProfileView(handle: handle)
        .toolbar {
          // 좁은 화면은 아래로 쓸어 닫고, 넓은 화면(가운데 시트)에만 닫기를 둔다(로그인 시트와 같다)
          if horizontalSizeClass == .regular {
            ToolbarItem(placement: .cancellationAction) {
              Button(role: .close) { dismiss() }
            }
          }
        }
    }
  }
}

#Preview {
  NavigationStack {
    PublicProfileView(handle: "harin_j")
  }
  .environment(SessionStore())
}
