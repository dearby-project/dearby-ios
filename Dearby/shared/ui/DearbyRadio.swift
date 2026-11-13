import SwiftUI

/// 고르기 줄 오른쪽의 동그라미(시안): 고르지 않으면 가는 선, 고르면 청록으로 굵게 찬다. 화면 읽기에서는 숨기고 줄이 선택 상태를 말한다
struct DearbyRadio: View {
  let isSelected: Bool

  var body: some View {
    Circle()
      .strokeBorder(
        isSelected ? Color(.tealFill) : Color(.textSecondary), lineWidth: isSelected ? 7 : 1.5
      )
      .frame(width: 22, height: 22)
      .accessibilityHidden(true)
  }
}

/// 여럿 고르는 줄의 표시: 고르면 체크 원, 아니면 빈 원
struct DearbyCheck: View {
  let isSelected: Bool

  var body: some View {
    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
      .font(.system(size: 22))
      .foregroundStyle(isSelected ? Color(.tealFill) : Color(.textSecondary))
      .accessibilityHidden(true)
  }
}
