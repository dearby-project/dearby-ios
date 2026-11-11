import SwiftUI

/// 활동 상세(시안 ③ ④): `GET /v1/activities/{id}` 응답으로 서버가 주는 것만 그린다(머리 → 일정 → 자격 → 장소 → 주최 → 구분 → 참여비 · 혜택).
/// 목록에서 열었으면 이미 가진 요약으로 머리를 먼저 그리고 응답이 오면 나머지를 채운다. 없는 활동(404)은 빈 상태 하나만 둔다.
/// 모집 중이면 아래 고정 버튼이 신청 링크(없으면 공식 안내)를, 아니면 공식 안내를 연다.
/// 이 화면은 `NavigationStack` 안에 push한다(탭 막대는 숨긴다). 구분 고르기 · 캘린더 · 겹침 확인 · 지도는 이슈 #19가 더한다
struct ActivityDetailView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openURL) private var openURL
  @State private var store: ActivityDetailStore
  @State private var program: PushedProgram?
  private let summary: ActivitySummary?

  init(destination: ActivityDestination) {
    _store = State(initialValue: ActivityDetailStore(id: destination.id))
    summary = destination.summary
  }

  var body: some View {
    ZStack {
      list
        .safeAreaInset(edge: .bottom) {
          if let cta {
            DearbyBottomCTAButton(title: cta.title) { openURL(cta.url) }
          }
        }
      if case .notFound = store.status {
        ContentUnavailableView("찾을 수 없는 활동이에요", systemImage: "questionmark.folder")
          .background(Color(.screenBackground))
      }
      // 요약 없이 바로 열었다가(링크) 못 받았으면 보여 줄 것이 없어 화면 전체가 실패다
      if case .failed(let message) = store.status, head == nil {
        ContentUnavailableView {
          Label("활동을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
        } description: {
          Text(message)
        } actions: {
          Button("다시 시도") { Task { await store.load(using: session) } }
            .buttonStyle(.borderedProminent)
        }
        .background(Color(.screenBackground))
      }
    }
    .background(Color(.screenBackground))
    .navigationTitle("활동")
    .navigationBarTitleDisplayMode(.inline)
    .toolbarVisibility(.hidden, for: .tabBar)
    .task { await store.load(using: session) }
  }

  private var head: ActivityHead? {
    if case .loaded(let activity) = store.status { return ActivityHead(activity) }
    return summary.map(ActivityHead.init)
  }

  private var list: some View {
    let today = CalendarDay.today()
    return List {
      if let head {
        Section {
          ActivityHeadView(head: head, today: today) {
            program = PushedProgram(destination: ProgramDestination(head.program))
          }
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
        }
      }
      switch store.status {
      case .loaded(let activity):
        ActivityDetailSections(activity: activity, today: today)
        if cta != nil {
          Section {
            Text("자격과 최신 일정은 공식 사이트에서 확인해 주세요.")
              .font(.dearby(.caption))
              .foregroundStyle(Color(.textSecondary))
              .listRowSeparator(.hidden)
          }
          .listRowInsets(.dearbyRow)
        }
      case .loading:
        Section {
          ProgressView()
            .frame(maxWidth: .infinity)
            .listRowSeparator(.hidden)
            .accessibilityLabel("불러오는 중")
        }
        .listRowInsets(.dearbyRow)
      case .failed(let message) where head != nil:
        Section {
          DearbyFailureRow(message: message) { Task { await store.load(using: session) } }
        }
      case .notFound, .failed:
        EmptyView()
      }
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .navigationDestination(item: $program) { ProgramDetailView(destination: $0.destination) }
    .refreshable { await store.load(using: session) }
  }

  // MARK: 고정 버튼

  private struct CallToAction {
    let title: String
    let url: URL
  }

  /// 모집 중이면 `신청하러 가기`(신청 링크, 없으면 공식 안내), 아니면 `공식 안내 보기`. 열 링크가 없으면 버튼이 없다
  private var cta: CallToAction? {
    guard case .loaded(let activity) = store.status else { return nil }
    if activity.recruitmentStatus == .open,
      let url = URL.web(activity.applyUrl) ?? URL.web(activity.officialUrl)
    {
      return CallToAction(title: "신청하러 가기", url: url)
    }
    if let url = URL.web(activity.officialUrl) {
      return CallToAction(title: "공식 안내 보기", url: url)
    }
    return nil
  }
}
