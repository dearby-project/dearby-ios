import SwiftUI

/// 진행 중 표시의 막대 셋(시안 14 `LIVE` 배지와 `오늘 시간표` 단추): 너비 2.5, 높이 5 · 10 · 7, 모서리 2. 장식이라 화면 읽기에서는 숨긴다
struct DearbyLiveBars: View {
  var color: Color = .white

  var body: some View {
    HStack(alignment: .bottom, spacing: 2) {
      ForEach([5.0, 10.0, 7.0], id: \.self) { height in
        RoundedRectangle(cornerRadius: 2, style: .continuous)
          .fill(color)
          .frame(width: 2.5, height: height)
      }
    }
    .frame(height: 10)
    .accessibilityHidden(true)
  }
}

/// 진행 중 알약(시안 `livep`): 청록 면 최소 56×28, 흰 막대 셋 + `LIVE` 12/700(`microBold`, 12pt 미만 라벨을 두지 않는다, 자간 .04em), 청록 그림자(`0 6px 18px rgba(0,127,128,.28)`).
/// 홈 · 내 활동 행의 왼쪽 열, 상태 글리프 줄 아래에 놓인다. 큰 글씨에서는 알약이 글자와 함께 커진다(고정 크기 틀에 가두면 `LIV…`로 잘린다).
/// 장식 막대는 숨기고 화면 읽기에는 `진행 중`.
///
/// 오늘 카드에서는 이 알약이 잠금 화면 띄우기 토글이다(계약 02 "잠금 화면의 진행 중 표시"): `isOn`이 켜짐(위 청록 모양)이고,
/// 꺼짐은 같은 크기에 면 없이 선(`divider`) + 보조 글자색(`textSecondary`)이며 그림자가 없다(`DearbyBadge(.muted)`와 같은 색).
/// 두 모양 사이는 색이 바뀌는 기본 애니메이션이고 동작 줄이기면 바로 바뀐다. 기본값(켜짐)은 내 활동 행의 "진행 중" 표시 그대로다
struct DearbyLivePill: View {
  var isOn = true

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    HStack(spacing: 5) {
      DearbyLiveBars(color: isOn ? .white : Color(.textSecondary))
      Text("LIVE").font(.dearby(.microBold)).tracking(0.48).lineLimit(1)
    }
    .foregroundStyle(isOn ? Color.white : Color(.textSecondary))
    .padding(.horizontal, 8)
    .frame(minWidth: 56, minHeight: 28)
    .fixedSize()
    .background(Color(.tealFill).opacity(isOn ? 1 : 0), in: .capsule)
    .overlay { Capsule().strokeBorder(Color(.divider), lineWidth: 1).opacity(isOn ? 0 : 1) }
    .shadow(color: Color(.primaryShadow).opacity(isOn ? 1 : 0), radius: 9, y: 6)
    .animation(reduceMotion ? nil : .default, value: isOn)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("진행 중")
  }
}
