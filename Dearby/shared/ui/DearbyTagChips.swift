import SwiftUI

/// 태그 칩 줄(시안 `chip`): 청록 글자의 민트 캡슐, 줄이 차면 다음 줄로. 누를 수 없어 화면 읽기에는 한 덩어리로 읽는다
struct DearbyTagChips: View {
  let names: [String]

  var body: some View {
    WrappingHStack(spacing: 6) {
      ForEach(names, id: \.self) { name in
        Text(name)
          .font(.dearby(.controlLabel))
          .foregroundStyle(Color.accentColor)
          .padding(.horizontal, 10)
          .padding(.vertical, 6)
          .background(Color(.tealSoft), in: .capsule)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(names.joined(separator: ", "))
  }
}
