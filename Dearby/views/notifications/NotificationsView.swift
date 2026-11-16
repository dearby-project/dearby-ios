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
            Button("모두 읽음") {
              Task {
                if await !notifications.markAllRead(using: session) {
                  toast = ToastMessage("읽음으로 바꾸지 못했어요. 잠시 뒤 다시 시도해 주세요")
                }
              }
            }
          }
        }
      }
      .dearbyToast($toast)
      .navigationDestination(item: $openedActivity) {
        ActivityDetailView(destination: $0.destination)
      }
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
              .onAppear {
                if item.id == notifications.items.last?.id {
                  Task { await notifications.loadMore(using: session) }
                }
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
    case .none: break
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
