import SwiftUI

/// 분할 전환(2026-11-17 평가 반영): 시스템 `Picker(.segmented)`는 높이 32에 비선택 글자 대비가 4.5:1에 못 미쳐서 직접 만든다.
/// 높이 44, 흰 면 + 1pt 구분선 테두리, 고른 칸은 민트 면 + `MintForeground` 글자(굵게), 안 고른 칸은 보조색 글자(흰 면 위 5:1).
/// 칸마다 `isSelected` 특성을 달아 화면 읽기에 고른 칸이 읽힌다. `fillsWidth`면 칸이 폭을 나눠 갖고 아니면 글자 폭이다
struct DearbySegmentedControl<Value: Hashable, Label: View>: View {
  let values: [Value]
  @Binding var selection: Value
  var fillsWidth = true
  @ViewBuilder let label: (Value) -> Label

  var body: some View {
    HStack(spacing: 2) {
      ForEach(values, id: \.self) { value in
        let isSelected = value == selection
        Button {
          selection = value
        } label: {
          label(value)
            .dearbyText(isSelected ? .controlLabel : .caption)
            .foregroundStyle(Color(isSelected ? .mintForeground : .textSecondary))
            .padding(.horizontal, 12)
            .frame(minWidth: 44, maxWidth: fillsWidth ? .infinity : nil, minHeight: 36)
            .background(
              isSelected ? Color(.tealSoft) : .clear,
              in: RoundedRectangle(cornerRadius: DearbyRadius.mark * 2, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
    .padding(4)
    .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 44)
    .background(Color(.card), in: .rect(cornerRadius: DearbyRadius.control, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: DearbyRadius.control, style: .continuous)
        .strokeBorder(Color(.cardBorder), lineWidth: 1)
    }
    .accessibilityElement(children: .contain)
  }
}
