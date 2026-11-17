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
