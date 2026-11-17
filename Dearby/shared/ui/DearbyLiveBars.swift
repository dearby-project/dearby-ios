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

/// 진행 중 알약(시안 `livep`): 청록 면 56×28, 흰 막대 셋 + `LIVE` 11/700(자간 .04em), 청록 그림자(`0 6px 18px rgba(0,127,128,.28)`).
/// 홈 · 내 활동 행의 왼쪽 열, 상태 글리프 줄 아래에 놓인다. 장식 막대는 숨기고 화면 읽기에는 `진행 중`
struct DearbyLivePill: View {
  var body: some View {
    HStack(spacing: 5) {
      DearbyLiveBars()
      Text("LIVE").font(.custom("Pretendard-Bold", size: 11, relativeTo: .caption2)).tracking(0.44)
    }
    .foregroundStyle(.white)
    .frame(width: 56, height: 28)
    .background(Color(.tealFill), in: .capsule)
    .shadow(color: Color(.primaryShadow), radius: 9, y: 6)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("진행 중")
  }
}
