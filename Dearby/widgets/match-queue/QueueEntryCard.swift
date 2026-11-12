import SwiftUI

/// 홈 맨 위의 오늘의 맞춤 대기열 카드(시안 ① ②). 로그인했으면 커버 더미와 본 수이고 누르면 대기열을 연다.
/// 로그인하지 않았으면 반짝이 타일과 로그인 안내이고 카드 어디를 눌러도 로그인 시트가 열린다(`action`이 그 일을 한다)
struct QueueEntryCard: View {
  let covers: [String]
  /// 둘째 줄 글
  let subtitle: String
  /// 로그아웃 상태: 커버 대신 반짝이 타일, 오른쪽에 로그인 버튼 모양
  let isSignedIn: Bool
  let action: () -> Void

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
            .font(.dearby(.innerTitle))
            .foregroundStyle(Color(.textPrimary))
          Text(subtitle)
            .font(.dearby(.caption))
            .foregroundStyle(Color(.textSecondary))
        }
        .lineLimit(1)
        Spacer(minLength: 0)
        if isSignedIn {
          Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
        } else {
          Text("로그인")
            .font(.dearby(.controlLabel))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color(.tealFill), in: Capsule())
        }
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 18)
      .background(
        LinearGradient(
          colors: [Color(.tealSoft), Color(.surface)], startPoint: .topLeading,
          endPoint: .bottomTrailing),
        in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
    .buttonStyle(.plain)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("오늘의 맞춤 대기열, \(subtitle)")
    .accessibilityAddTraits(.isButton)
  }

  /// 커버 더미: 34×44 세 장이 12씩 겹친다
  private var coverStack: some View {
    HStack(spacing: -12) {
      ForEach(Array(covers.prefix(3).enumerated()), id: \.offset) { _, name in
        Image(name)
          .resizable()
          .scaledToFill()
          .frame(width: 34, height: 44)
          .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
          .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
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
      .background(Color(.tealFill), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
      .accessibilityHidden(true)
  }
}
