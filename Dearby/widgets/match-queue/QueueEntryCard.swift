import SwiftUI

/// 홈 · 발견의 오늘의 맞춤 대기열 카드(시안 ① ②). 로그아웃이면 홈에만 있고 반짝이 타일과 로그인 안내이며 카드 어디를 눌러도 로그인 시트가 열린다(발견에는 로그아웃 카드가 없다). 로그인했으면 서버 대기열의 커버 더미와 본 수이고 누르면 대기열을 연다.
/// 받는 동안은 반짝이 타일과 "불러오는 중이에요", 받지 못하면 "불러오지 못했어요. 눌러서 다시 시도"(누르면 다시 받는다),
/// 오늘 고른 활동이 없으면 "오늘 고른 활동이 없어요"(누르면 끝 화면)
struct QueueEntryCard: View {
  @Environment(MatchQueueModel.self) private var queue
  @Environment(SessionStore.self) private var session
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.openLogin) private var openLogin
  /// 끝 화면의 닫기 단추 글: 홈에서 열면 "홈으로", 발견에서 열면 "닫기"
  var closeTitle = "홈으로"

  var body: some View {
    Button(action: action) {
      HStack(spacing: 14) {
        if isSignedIn && !queue.items.isEmpty {
          coverStack
        } else {
          sparkleTile
        }
        VStack(alignment: .leading, spacing: 1) {
          Text("오늘의 맞춤 대기열")
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
          Text(subtitle)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        // 큰 글씨에서 제목이 `오늘의 맞…`으로 잘리지 않게 두 줄까지 둔다
        .lineLimit(2)
        Spacer(minLength: 0)
        if isSignedIn {
          Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
        } else {
          Text("로그인")
            .dearbyText(.controlLabel)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color(.tealFill), in: Capsule())
        }
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 18)
      .background { surface }
    }
    .buttonStyle(.dearbyPress)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("오늘의 맞춤 대기열, \(subtitle)")
    .accessibilityAddTraits(.isButton)
    // 로그인 · 로그아웃 · 계정 바뀜마다 맞춘다(받아 둔 것이 신선하면 다시 받지 않는다)
    .task(id: session.userID) {
      if isSignedIn { await queue.loadIfNeeded(using: session) }
    }
  }

  private var isSignedIn: Bool { session.userID != nil }

  /// 로그아웃이면 로그인 안내 글이다
  private var subtitle: String {
    isSignedIn ? queue.entrySubtitle : "나에게 맞는 활동을 골라 드려요"
  }

  /// 받지 못했으면 다시 받고, 아니면 연다(오늘 고른 활동이 없어도 끝 화면이 열린다)
  private func action() {
    if !isSignedIn {
      openLogin()
    } else if queue.status == .idle || queue.status == .loading {
      return
    } else if queue.status == .failed {
      Task { await queue.load(using: session) }
    } else {
      queue.open(closeTitle: closeTitle)
    }
  }

  /// 카드 면(웹 QueueCard · 시안 `.qc`): 라이트는 민트 그러데이션 #E3F3F2 → #F4F8F8, 다크는 카드 면 하나(가는 테두리로 경계)
  @ViewBuilder private var surface: some View {
    let shape = RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
    if colorScheme == .dark {
      shape.fill(Color(.card))
        .shadow(color: Color(.cardShadow), radius: 7, y: 2)
        .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
    } else {
      shape
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0xE3 / 255, green: 0xF3 / 255, blue: 0xF2 / 255), Self.gradientEnd,
            ],
            startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .shadow(color: Color(.cardShadow), radius: 7, y: 2)
        .overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
    }
  }

  private static let gradientEnd = Color(red: 0xF4 / 255, green: 0xF8 / 255, blue: 0xF8 / 255)

  /// 커버 더미: 34×44 세 장이 12씩 겹친다
  private var coverStack: some View {
    HStack(spacing: -12) {
      ForEach(queue.items.prefix(3)) { item in
        QueueCoverTile(program: item.program, logoSize: 18)
          .frame(width: 34, height: 44)
          .clipShape(RoundedRectangle(cornerRadius: DearbyRadius.mark, style: .continuous))
          .overlay(
            RoundedRectangle(cornerRadius: DearbyRadius.mark, style: .continuous)
              .strokeBorder(Color(.screenBackground), lineWidth: 2))
      }
    }
    .padding(.leading, 12)
    .accessibilityHidden(true)
  }

  private var sparkleTile: some View {
    Image(systemName: "sparkles")
      .font(.system(size: 18, weight: .semibold))
      .foregroundStyle(.white)
      .frame(width: 34, height: 44)
      .background(
        Color(.tealFill), in: RoundedRectangle(cornerRadius: DearbyRadius.mark, style: .continuous)
      )
      .accessibilityHidden(true)
  }
}
