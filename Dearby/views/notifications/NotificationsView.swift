import SwiftUI

/// 홈 오른쪽 위 종으로 들어가는 값
struct NotificationsDestination: Hashable {}

/// 알림 목록(시안 ㉗-g, 서버 notification.md "내 알림"): 보낸 날(서울)로 묶은 최신순 목록이다.
/// 줄은 왼쪽 안 읽음 점 · 원형 그림(없으면 `subject` 첫 글자) · 굵은 주어가 섞인 한 문장과 시각 · 있으면 오른쪽 썸네일이다.
/// 누르면 그 알림을 읽음으로 하고 열 곳(활동 상세 · 받은 명함 · 상대 프로필 · QR 탭)으로 간다. 오른쪽 위 `모두 읽음`은 안 읽은 알림이 있을 때만 보인다
struct NotificationsView: View {
  @Environment(SessionStore.self) private var session
  @Environment(NotificationsStore.self) private var notifications
  @Environment(AppRouter.self) private var router
  @State private var openedActivity: PushedActivity?
  @State private var openedOrganization: PushedOrganization?
  @State private var opensClubRequests = false
  @State private var opensPastActivityRequests = false
  /// 선발 결과 묻기에 이 화면에서 답한 알림(id → 남긴 글. `아직 몰라요`는 빈 글)
  @State private var answered: [String: String] = [:]
  @State private var answering: String?
  @State private var toast: ToastMessage?

  var body: some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("알림")
      .toolbarVisibility(.hidden, for: .tabBar)
      .toolbar {
        if notifications.unreadCount > 0 {
          ToolbarItem(placement: .topBarTrailing) {
            Button {
              Task {
                if await !notifications.markAllRead(using: session) {
                  toast = ToastMessage("읽음으로 바꾸지 못했어요. 잠시 뒤 다시 시도해 주세요")
                }
              }
            } label: {
              DearbyToolbarLabel("모두 읽음")
            }
          }
        }
      }
      .dearbyToast($toast)
      .navigationDestination(item: $openedActivity) {
        ActivityDetailView(destination: $0.destination)
      }
      .navigationDestination(item: $openedOrganization) {
        OrganizationDetailView(destination: $0.destination)
      }
      .navigationDestination(isPresented: $opensClubRequests) { AffiliationsView() }
      .navigationDestination(isPresented: $opensPastActivityRequests) { PastActivityAddView() }
      .task { await notifications.load(using: session) }
  }

  @ViewBuilder
  private var content: some View {
    switch notifications.status {
    case .loaded where notifications.items.isEmpty:
      ContentUnavailableView {
        Label("아직 받은 알림이 없어요", systemImage: "bell")
      } description: {
        Text("모집이 열리거나 명함을 주고받으면 여기에 남아요")
      }
    case .loaded:
      list
    case .failed:
      ContentUnavailableView {
        Label(notifications.failureMessage ?? "", systemImage: "bell.slash")
      } actions: {
        Button("다시 불러오기") { Task { await notifications.load(using: session) } }
          .buttonStyle(.dearby())
      }
    case .idle, .loading:
      ProgressView()
    }
  }

  private var list: some View {
    let today = CalendarDay.today()
    return List {
      Group {
        ForEach(groups) { group in
          Section {
            ForEach(group.items) { item in
              Button {
                open(item)
              } label: {
                NotificationRow(item: item)
              }
              .listRowInsets(.dearbyRow)
              .listRowSeparator(
                item.stageQuestion != nil && (item.isUnread || answered[item.id] != nil)
                  ? .hidden : .automatic, edges: .bottom
              )
              .onAppear {
                if item.id == notifications.items.last?.id {
                  Task { await notifications.loadMore(using: session) }
                }
              }
              // 답할 수 있는 것은 아직 읽지 않은 묻기(이 화면에서 답했으면 남긴 결과)
              if let question = item.stageQuestion, item.isUnread || answered[item.id] != nil {
                stageQuestionRow(item, question)
                  .listRowInsets(.dearbyRow)
                  .listRowSeparator(.hidden, edges: .top)
              }
            }
          } header: {
            DearbyDayHeader(day: group.day, today: today)
          }
        }
        DearbyMoreFooter(state: notifications.more, centered: true) {
          Task { await notifications.loadMore(using: session) }
        }
      }
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .refreshable { await notifications.load(using: session) }
  }

  /// 서버 순서(최신순)를 지키며 보낸 날(서울)이 같은 것을 한 묶음으로
  private var groups: [NotificationDayGroup] {
    var result: [NotificationDayGroup] = []
    for item in notifications.items {
      let day = CalendarDay.today(now: item.createdAt)
      if let last = result.indices.last, result[last].day == day {
        result[last].items.append(item)
      } else {
        result.append(NotificationDayGroup(day: day, items: [item]))
      }
    }
    return result
  }

  private func open(_ item: AppNotification) {
    Task { await notifications.markRead(id: item.id, using: session) }
    switch item.target {
    case .activity(let id):
      openedActivity = PushedActivity(destination: ActivityDestination(id: id))
    case .assignment(let id, let assignmentID):
      openedActivity = PushedActivity(
        destination: ActivityDestination(id: id, assignmentID: assignmentID))
    case .receivedCard(let id): router.openReceived(id: id)
    case .profile(let handle): router.openProfile(handle: handle)
    case .qr: router.selectedTab = .qr
    case .organization(let id):
      openedOrganization = PushedOrganization(destination: OrganizationDestination(id: id))
    case .clubRequests: opensClubRequests = true
    case .pastActivityRequests: opensPastActivityRequests = true
    case .none: break
    }
  }

  // MARK: 선발 결과 묻기

  /// 줄 아래의 `통과` · `탈락` · `아직 몰라요`(서버 notification.md "선발 결과 묻기", Android와 같은 동작).
  /// 통과 · 탈락은 알림이 실어 온 선택지로 `PUT /v1/stage-records/{scheduleId}`를 바로 보내고 읽음으로 한다. 아직 몰라요는 읽음만(다음 날 다시 묻는다)
  @ViewBuilder
  private func stageQuestionRow(_ item: AppNotification, _ question: StageQuestion) -> some View {
    if let done = answered[item.id] {
      if !done.isEmpty {
        Label(done, systemImage: "checkmark.circle.fill")
          .dearbyText(.controlLabel)
          .foregroundStyle(Color.accentColor)
          .padding(.leading, 64)
      }
    } else {
      HStack(spacing: 8) {
        if let passed = question.passedOptionID {
          Button("통과") { answer(item, question, optionID: passed, done: "통과로 남겼어요") }
            .buttonStyle(.dearby(.mint, size: .small))
        }
        if let failed = question.failedOptionID {
          Button("탈락") { answer(item, question, optionID: failed, done: "탈락으로 남겼어요") }
            .buttonStyle(.dearby(.outline, size: .small))
        }
        Button("아직 몰라요") {
          answered[item.id] = ""
          Task { await notifications.markRead(id: item.id, using: session) }
        }
        .buttonStyle(.dearby(.outline, size: .small))
        if answering == item.id { ProgressView().controlSize(.small) }
      }
      .disabled(answering != nil)
      .padding(.leading, 64)
    }
  }

  private func answer(
    _ item: AppNotification, _ question: StageQuestion, optionID: String, done: String
  ) {
    answering = item.id
    Task {
      defer { answering = nil }
      do {
        #if DEBUG
          if !DebugFixtures.isOn {
            _ = try await StageRecords.set(
              scheduleID: question.scheduleID, optionID: optionID, using: session)
          }
        #else
          _ = try await StageRecords.set(
            scheduleID: question.scheduleID, optionID: optionID, using: session)
        #endif
        answered[item.id] = done
        toast = ToastMessage(done)
        await notifications.markRead(id: item.id, using: session)
      } catch {
        toast = ToastMessage(StageRecords.failureMessage(for: error))
      }
    }
  }
}

private struct NotificationDayGroup: Identifiable {
  let day: CalendarDay
  var items: [AppNotification]

  var id: String { day.isoDate }
}

/// 알림 한 줄(시안 ㉗-g): 안 읽음 점 | 원형 그림 | 굵은 주어 + 나머지 글, 아래 시각 | 썸네일(있을 때만)
private struct NotificationRow: View {
  let item: AppNotification
  @ScaledMetric(relativeTo: .body) private var thumbnail: CGFloat = 48

  var body: some View {
    let parts = item.messageParts
    HStack(alignment: .top, spacing: 12) {
      Circle()
        .fill(item.isUnread ? Color.accentColor : .clear)
        .frame(width: 8, height: 8)
        .padding(.top, 18)
        .accessibilityHidden(true)
      DearbyAvatar(
        name: item.subject, imageURL: URL.web(item.iconUrl), diameter: 44, style: .headline)
      VStack(alignment: .leading, spacing: 4) {
        Text(
          "\(Text(parts.bold).font(.dearby(.innerTitle)))\(Text(parts.rest).font(.dearby(.body)))"
        )
        .foregroundStyle(Color(.textPrimary))
        .fixedSize(horizontal: false, vertical: true)
        Text(Self.time(item.createdAt))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if let url = URL.web(item.thumbnailUrl) {
        AsyncImage(url: url) { image in
          image.resizable().scaledToFill()
        } placeholder: {
          Color(.tealSoft)
        }
        .frame(width: thumbnail, height: thumbnail)
        .clipShape(.rect(cornerRadius: DearbyRadius.control))
        .accessibilityHidden(true)
      }
    }
    .contentShape(.rect)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      item.isUnread ? "읽지 않음, \(item.message)" : item.message
    )
    .accessibilityValue(Self.time(item.createdAt))
  }

  /// 서울 시각 `09:12`
  private static func time(_ date: Date) -> String {
    let parts = CalendarDay.seoul.dateComponents([.hour, .minute], from: date)
    return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
  }
}
