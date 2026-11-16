import SwiftUI

/// 홈 맨 위의 오늘의 맞춤 대기열 카드(시안 ① ②). 로그인했으면 커버 더미와 본 수이고 누르면 대기열을 연다.
/// 로그인하지 않았으면 반짝이 타일과 로그인 안내이고 카드 어디를 눌러도 로그인 시트가 열린다(`action`이 그 일을 한다)
struct QueueEntryCard: View {
  let programs: [QueueProgram]
  /// 둘째 줄 글
  let subtitle: String
  /// 로그아웃 상태: 커버 대신 반짝이 타일, 오른쪽에 로그인 버튼 모양
  let isSignedIn: Bool
  let action: () -> Void
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    Button(action: action) {
      HStack(spacing: 14) {
        if isSignedIn {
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
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("오늘의 맞춤 대기열, \(subtitle)")
    .accessibilityAddTraits(.isButton)
  }

  /// 카드 면(웹 QueueCard): 라이트는 민트 그러데이션 #E3F3F2 → #F4F8F8, 다크는 카드 면 하나(가는 테두리로 경계)
  @ViewBuilder private var surface: some View {
    let shape = RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
    if colorScheme == .dark {
      shape.fill(Color(.card)).overlay { shape.strokeBorder(Color(.cardBorder), lineWidth: 0.5) }
    } else {
      shape.fill(
        LinearGradient(
          colors: [Color(red: 0xE3 / 255, green: 0xF3 / 255, blue: 0xF2 / 255), Self.gradientEnd],
          startPoint: .topLeading, endPoint: .bottomTrailing))
    }
  }

  private static let gradientEnd = Color(red: 0xF4 / 255, green: 0xF8 / 255, blue: 0xF8 / 255)

  /// 커버 더미: 34×44 세 장이 12씩 겹친다
  private var coverStack: some View {
    HStack(spacing: -12) {
      ForEach(programs.prefix(3)) { program in
        QueueCoverTile(program: program, logoSize: 18)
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
