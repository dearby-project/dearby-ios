import SwiftUI

/// 내 프로필에서 들어가는 "찜한 활동" 화면으로 가는 값
nonisolated struct BookmarkedActivitiesDestination: Hashable, Sendable {}

/// 찜한 활동(계약 02: 찜과 관심 있어요는 북마크 "찜" 하나이고 다시 볼 곳은 내 프로필의 이 화면 하나다, 서버 `GET /v1/bookmarks/me`).
/// 찜한 때의 최근 순의 활동 목록이고 한 줄은 발견 목록의 줄(`ActivityRow`)과 같다(모집이 끝난 활동도 남아 줄이 상태를 말한다). 누르면 활동 상세.
/// 줄을 왼쪽으로 밀면(또는 화면 읽기 동작) `찜 취소`로 목록에서 빠진다. 끝에서 `cursor`로 다음 쪽을 받는다
struct BookmarkedActivitiesView: View {
  @Environment(SessionStore.self) private var session
  @State private var store = BookmarksStore()
  @State private var toast: ToastMessage?

  var body: some View {
    List {
      Group {
        switch store.status {
        case .loaded where store.items.isEmpty:
          Section {
            DearbyEmptyLine(text: "아직 찜한 활동이 없어요", systemImage: "bookmark")
            Text("맞춤 대기열이나 활동 상세에서 찜하면 여기에 모여요")
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .frame(maxWidth: .infinity)
              .listRowSeparator(.hidden)
          }
        case .loaded:
          Section {
            ForEach(store.items) { item in
              NavigationLink(value: ActivityDestination(item.activity)) {
                ActivityRow(activity: item.activity, style: .countdown)
              }
              .listRowInsets(.dearbyRow)
              .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button("찜 취소", role: .destructive) { unbookmark(item) }
              }
              .accessibilityAction(named: "찜 취소") { unbookmark(item) }
              .onAppear {
                if item.id == store.items.last?.id {
                  Task { await store.loadMore(using: session) }
                }
              }
            }
          } header: {
            Text("\(store.totalCount)개")
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .textCase(nil)
          }
          DearbyMoreFooter(state: store.moreState, centered: true) {
            Task { await store.retryLoadMore(using: session) }
          }
        case .failed:
          Section {
            DearbyFailureRow(message: store.failureMessage ?? "", centered: true) {
              Task { await store.load(using: session) }
            }
          }
        case .idle, .loading:
          Section {
            ForEach(0..<4, id: \.self) { index in
              ActivityRowPlaceholder(announcesLoading: index == 0).listRowInsets(.dearbyRow)
            }
          }
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("찜한 활동")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .refreshable { await store.load(using: session) }
    .task(id: session.userID) { await store.load(using: session) }
  }

  private func unbookmark(_ item: BookmarkedActivity) {
    Task {
      if await !store.unbookmark(item, using: session) {
        toast = ToastMessage("찜 취소를 하지 못했어요. 잠시 뒤 다시 시도해 주세요")
      }
    }
  }
}
