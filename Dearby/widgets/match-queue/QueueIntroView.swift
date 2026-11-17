import SwiftUI

/// 맞춤 대기열 진입 화면(시안 ㉒-0): 오늘의 카드가 아래에서 올라와 겹쳐 쌓인다. 아래 카드부터 차례로 올라오고,
/// 위로 갈수록 14씩 올라가고 4.5%씩 작아지며 번갈아 기운다. `items`는 위에 놓일 카드부터(지금 볼 카드가 맨 위)다.
/// 쌓이는 움직임은 `isStacked`가 켜질 때 일어난다(동작 줄이기면 움직임 없이 처음부터 쌓인 모습이다)
struct QueueIntroView: View {
  let items: [QueueItem]
  /// 서버가 프로필과 기록을 썼는지(아니면 마감이 가까운 순)
  let isPersonalized: Bool
  let isStacked: Bool
  let onStart: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let rotations: [Double] = [0, -2, 2, -1.5, 1.5, -2, 2]
  /// 모든 카드가 이 시간 안에 올라온다(웹과 같은 0.3초 안, 한 장이 올라오는 0.2초 + 카드 사이 간격 합 0.1초)
  private static let staggerTotal = 0.1

  var body: some View {
    VStack(spacing: 34) {
      Spacer(minLength: 0)
      ZStack(alignment: .bottom) {
        ForEach(Array(stack.enumerated().reversed()), id: \.element.id) { n, item in
          card(item, n: n)
        }
      }
      .frame(width: 220, height: 300)
      .accessibilityHidden(true)
      VStack(spacing: 6) {
        Text("오늘 활동 \(items.count)개를 골랐어요")
          .dearbyText(.section)
          .foregroundStyle(Color(.textPrimary))
        Text(isPersonalized ? "프로필과 활동 기록을 바탕으로" : "마감이 가까운 순으로")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .multilineTextAlignment(.center)
      Spacer(minLength: 0)
      DearbyBottomCTAButton(title: "첫 카드 보기", action: onStart)
    }
    .frame(maxWidth: .infinity)
  }

  /// 쌓이는 카드는 일곱 장까지
  private var stack: [QueueItem] { Array(items.prefix(7)) }

  private var shown: Bool { isStacked || reduceMotion }

  private func card(_ item: QueueItem, n: Int) -> some View {
    let delay =
      Double(stack.count - 1 - n) * Self.staggerTotal / Double(max(stack.count - 1, 1))
    return QueueCoverTile(program: item.program, logoSize: 64)
      .frame(width: 220, height: 260)
      .clipShape(RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
          .strokeBorder(Color(.cardBorder), lineWidth: 1)
      }
      .scaleEffect(1 - Double(n) * 0.045)
      .rotationEffect(.degrees(Self.rotations[n % Self.rotations.count]))
      .offset(y: shown ? Double(n) * -14 : 400)
      .opacity(shown ? 1 : 0)
      .animation(reduceMotion ? nil : .easeOut(duration: 0.2).delay(delay), value: shown)
  }
}
