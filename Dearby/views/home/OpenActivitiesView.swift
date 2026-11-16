import SwiftUI

/// 홈의 "모두 보기"가 여는 화면으로 가는 값
nonisolated struct OpenActivitiesDestination: Hashable, Sendable {}

/// 지원할 수 있는 활동의 전체 목록(계약 "홈의 오늘과 내 활동"의 "모두", 웹 `/activities`): 홈의 같은 묶음을 끝까지 이어 받는다.
/// 한 줄은 프로그램 하나의 대표 회차이고 마감이 가까운 순, 웹처럼 마감 날짜 소제목으로 묶고 줄에는 마감 시각을 쓴다. 목록 끝에서 `cursor`로 다음 쪽을 받고 겹친 줄은 id로 거른다
struct OpenActivitiesView: View {
  @Environment(SessionStore.self) private var session
  @State private var store = DiscoverFeedStore(recruitmentStatus: .open)

  var body: some View {
    let today = CalendarDay.today()
    List {
      Group {
        switch store.status {
        case .loaded where store.lines.isEmpty:
          Section { DearbyEmptyLine(text: "아직 모집 중인 활동이 없어요", systemImage: "tray") }
        case .loaded:
          ForEach(ActivityLabels.groupByDay(store.activities, status: .open)) { group in
            Section {
              ForEach(group.items) { activity in
                NavigationLink(value: ActivityDestination(activity)) {
                  ActivityRow(activity: activity)
                }
                .listRowInsets(.dearbyRow)
                .onAppear {
                  if activity.id == store.lines.last?.id {
                    Task { await store.loadMore(using: session) }
                  }
                }
              }
            } header: {
              if let day = group.day { DearbyDayHeader(day: day, today: today) }
            }
          }
          DearbyMoreFooter(state: store.moreState, centered: true) {
            Task { await store.retryLoadMore(using: session) }
          }
        case .failed:
          Section {
            DearbyFailureRow(message: store.failureMessage ?? "", centered: true) {
              Task { await store.refresh(using: session) }
            }
          }
        case .idle, .loading:
          Section {
            ForEach(0..<5, id: \.self) { index in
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
    .dearbyLeadingTitle("지원할 수 있는 활동")
    .toolbarVisibility(.hidden, for: .tabBar)
    .refreshable { await store.refresh(using: session) }
    .task { await store.loadIfNeeded(using: session) }
  }
}
