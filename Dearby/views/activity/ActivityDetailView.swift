import SwiftUI

/// 활동 상세(시안 ③ ④): `GET /v1/activities/{id}` 응답으로 서버가 주는 것만 그린다(머리 → 일정 → 자격 → 장소 → 주최 → 구분 → 참여비 · 혜택).
/// 목록에서 열었으면 이미 가진 요약으로 머리를 먼저 그리고 응답이 오면 나머지를 채운다. 없는 활동(404)은 빈 상태 하나만 둔다.
/// 구분이 있으면 머리의 구분 줄에서 묶음마다 항목을 고르고, 화면의 값은 고른 항목으로 해석한 것이다(시안 ③-c ~ ③-i).
/// 고른 항목은 이 화면에만 있다(담기와 함께 저장하는 것은 다음 차례). 고른 뒤 값이 달라진 칸은 아래 토스트로 알린다(③-i).
/// 모집 중이면 아래에 떠 있는 버튼이 신청 링크(없으면 공식 안내)를, 아니면 공식 안내를 연다.
/// 이 화면은 `NavigationStack` 안에 push한다(탭 막대는 숨긴다). 캘린더 · 겹침 확인 · 지도는 이슈 #19의 다음 차례
struct ActivityDetailView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openURL) private var openURL
  @State private var store: ActivityDetailStore
  @State private var program: PushedProgram?
  /// 고른 구분 항목 id(묶음마다 하나까지)
  @State private var chosen: Set<String> = []
  @State private var toast: ToastMessage?
  private let summary: ActivitySummary?

  init(destination: ActivityDestination) {
    _store = State(initialValue: ActivityDetailStore(id: destination.id))
    summary = destination.summary
  }

  var body: some View {
    ZStack {
      list
        // 토스트는 떠 있는 버튼 위에 뜨도록 막대보다 안쪽에 붙인다
        .dearbyToast($toast, duration: .seconds(2.5))
        .dearbyFloatingBar {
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
    .dearbyLeadingTitle("활동")
    .toolbarVisibility(.hidden, for: .tabBar)
    .task { await store.load(using: session) }
  }

  private var head: ActivityHead? {
    if case .loaded(let activity) = store.status { return ActivityHead(activity, chosen: chosen) }
    return summary.map(ActivityHead.init)
  }

  private var list: some View {
    let today = CalendarDay.today()
    let head = head
    let trackPicker = picker(head?.trackGroups ?? [])
    return List {
      if let head {
        Section {
          ActivityHeadView(head: head, today: today, trackPicker: trackPicker) {
            program = PushedProgram(destination: ProgramDestination(head.program))
          }
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
        }
      }
      switch store.status {
      case .loaded(let activity):
        ActivityDetailSections(
          activity: activity, resolved: activity.resolved(chosen), picker: trackPicker,
          today: today)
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

  // MARK: 구분 고르기

  private func picker(_ groups: [ActivityTrackGroup<ActivityTrackSummary>]) -> ActivityTrackPicker {
    ActivityTrackPicker(groups: groups, chosen: chosen) { choice in
      guard let choice else {
        chosen = []
        return
      }
      let before = chosen
      chosen = before.subtracting(choice.group.tracks.map(\.id)).union([choice.trackID])
      // 요약만 있을 때(상세를 받기 전) 고르면 값이 아직 없어 알릴 것도 없다
      guard case .loaded(let activity) = store.status,
        let track = choice.group.tracks.first(where: { $0.id == choice.trackID })
      else { return }
      if let message = ActivityChoices.changeMessage(
        activity, from: before, to: chosen, basis: "\(track.name) \(choice.group.name)")
      {
        toast = ToastMessage(message)
      }
    }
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
