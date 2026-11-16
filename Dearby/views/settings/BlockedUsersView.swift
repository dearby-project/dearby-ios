import SwiftUI

/// 설정 › 차단한 사람(서버 block.md `GET /v1/blocks/me`): 최근에 차단한 순으로 사진 · 닉네임 · @핸들 · 차단한 날과 `풀기`.
/// 풀기는 확인 없이 바로 푼다(되돌리려면 다시 차단하면 된다). 위에 차단하면 무엇이 바뀌는지 한 줄로 알린다
struct BlockedUsersView: View {
  @Environment(SessionStore.self) private var session
  @Environment(BlocksStore.self) private var blocks
  @State private var toast: ToastMessage?

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        Text("차단한 사람과는 명함을 주고받을 수 없고 참가자 목록에서 서로 보이지 않아요. 차단해도 상대에게 알리지 않아요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 16)
          .padding(.top, 12)
        content
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 40)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("차단한 사람")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .refreshable { await blocks.load(using: session) }
    .task { await blocks.load(using: session) }
  }

  @ViewBuilder
  private var content: some View {
    switch blocks.status {
    case .idle,
      .loading where blocks.items.isEmpty:
      ProgressView()
        .frame(maxWidth: .infinity, minHeight: 160)
        .accessibilityLabel("불러오는 중")
    case .failed(let message) where blocks.items.isEmpty:
      DearbyFailureRow(message: message, centered: true) {
        Task { await blocks.load(using: session) }
      }
      .padding(.top, 40)
    default:
      if blocks.items.isEmpty {
        DearbyEmptyLine(text: "차단한 사람이 없어요", systemImage: "person.crop.circle.badge.checkmark")
          .padding(.top, 48)
      } else {
        DearbyGroupSection {
          ForEach(blocks.items) { user in
            row(user)
          }
        }
      }
    }
  }

  private func row(_ user: BlockedUser) -> some View {
    DearbyGroupRow(minHeight: 64) {
      HStack(spacing: 12) {
        DearbyAvatar(
          name: user.name, imageURL: URL.web(user.imageUrl), diameter: 40, style: .headline)
        VStack(alignment: .leading, spacing: 2) {
          Text(user.name)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(2)
          // 큰 글씨에서 잘리지 않게 핸들과 차단한 날을 두 줄로 둔다
          Text("@\(user.handle)")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .lineLimit(1)
            .truncationMode(.middle)
          Text("\(Self.blockedDay(user.blockedAt)) 차단")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.vertical, 10)
      .accessibilityElement(children: .combine)
    } trailing: {
      Button("풀기") {
        blocks.unblock(
          BlockTarget(handle: user.handle, name: user.name), using: session, toast: $toast)
      }
      .buttonStyle(.dearby(.outline, size: .small))
      .disabled(blocks.busyHandle != nil)
      .accessibilityLabel("\(user.name)님 차단 풀기")
    }
  }

  /// `11월 17일 (화)`(서울 날짜, 올해가 아니면 연도)
  private static func blockedDay(_ date: Date) -> String {
    CalendarDay.today(now: date).text(.parenthesized, today: .today())
  }
}

#Preview {
  NavigationStack {
    BlockedUsersView()
  }
  .environment(SessionStore())
  .environment(
    BlocksStore(items: [
      BlockedUser(handle: "user_4", name: "넷", imageUrl: nil, blockedAt: .now)
    ]))
}
