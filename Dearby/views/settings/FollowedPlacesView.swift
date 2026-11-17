import SwiftUI

/// 설정 › 팔로우한 곳(계약 02 "팔로우" · 서버 follow.md `GET /v1/follows/me`): 조직과 시리즈 두 묶음, 팔로우한 최근 순.
/// 줄을 누르면 그 조직 · 시리즈 화면이고 왼쪽으로 밀면 `팔로우 취소`다(확인 없이 바로 취소하고, 다시 하려면 그 화면에서 팔로우한다).
/// 새 모집이 시작되면 알림이 온다는 것을 위에 한 줄로 알린다. 누가 팔로우했는지는 어디에도 보이지 않는다.
/// 줄을 누르는 이동은 부르는 `NavigationStack`의 `dearbyDetailDestinations()`가 받는다
struct FollowedPlacesView: View {
  @Environment(SessionStore.self) private var session
  @State private var follows = MyFollowsStore()
  @State private var toast: ToastMessage?

  var body: some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("팔로우한 곳")
      .toolbarVisibility(.hidden, for: .tabBar)
      .dearbyToast($toast)
      .task { await follows.load(using: session) }
  }

  @ViewBuilder
  private var content: some View {
    switch follows.status {
    case .idle, .loading:
      ProgressView()
        .accessibilityLabel("불러오는 중")
    case .failed(let message):
      ContentUnavailableView {
        Label(message, systemImage: "wifi.exclamationmark")
      } actions: {
        Button("다시 시도") { Task { await follows.load(using: session) } }
          .buttonStyle(.dearby())
      }
    case .loaded where follows.organizations.isEmpty && follows.programs.isEmpty:
      ContentUnavailableView {
        Label("팔로우한 곳이 없어요", systemImage: "plus.circle")
      } description: {
        Text("조직이나 시리즈 화면에서 팔로우하면 새 모집이 시작될 때 알려 드려요")
      }
    case .loaded:
      list
    }
  }

  private var list: some View {
    List {
      Section {
        Text("팔로우한 곳에 새 모집이 시작되면 알림을 보내요. 누가 팔로우했는지는 아무에게도 보이지 않아요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .listRowBackground(Color.clear)
          .listRowSeparator(.hidden)
      }
      if !follows.organizations.isEmpty {
        Section {
          ForEach(follows.organizations) { item in
            NavigationLink(value: OrganizationDestination(item.organization)) {
              ChildOrganizationRow(organization: item.organization)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
              cancelButton(for: item.organization.name) {
                await follows.unfollow(item, using: session)
              }
            }
          }
        } header: {
          Text("조직")
        }
        .dearbyRowSurface()
      }
      if !follows.programs.isEmpty {
        Section {
          ForEach(follows.programs) { item in
            NavigationLink(value: ProgramDestination(item.program)) {
              FollowedProgramRow(program: item.program)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
              cancelButton(for: item.program.name) {
                await follows.unfollow(item, using: session)
              }
            }
          }
        } header: {
          Text("시리즈")
        }
        .dearbyRowSurface()
      }
    }
    .dearbyInsetList()
    .refreshable { await follows.load(using: session) }
  }

  private func cancelButton(for name: String, perform: @escaping () async -> String?) -> some View {
    Button(role: .destructive) {
      Task {
        if let failure = await perform() { toast = ToastMessage(failure) }
      }
    } label: {
      Label("팔로우 취소", systemImage: "minus.circle")
    }
    .accessibilityLabel("\(name) 팔로우 취소")
  }
}

/// 팔로우한 시리즈 한 줄: 썸네일 + 이름, 아래 여는 쪽 이름
private struct FollowedProgramRow: View {
  let program: Program

  var body: some View {
    HStack(spacing: 12) {
      ProgramThumbnail(program: program, size: 64)
      VStack(alignment: .leading, spacing: 3) {
        if let hostName = program.hostName {
          Text(hostName)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .lineLimit(1)
        }
        Text(program.name)
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(program.hostName.map { "\(program.name), \($0)" } ?? program.name)
  }
}

#Preview {
  NavigationStack {
    FollowedPlacesView()
  }
  .environment(SessionStore())
}
