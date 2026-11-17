import SwiftUI

/// 분할 전환(시안 `.seg`): 회색 알약 바닥(`GroupFill`, 안쪽 3) 위에 고른 칸이 흰 알약(다크는 조작 면 `Control`) + 작은 그림자(`0 1 4 rgba(0,0,0,.12)`)로 놓이고
/// 글자는 13/600, 고른 칸은 기본색 · 안 고른 칸은 보조색이다. 시스템 `Picker(.segmented)`는 높이 32에 비선택 글자 대비가 4.5:1에 못 미쳐 직접 만든다(칸 높이 38 + 안쪽 3으로 누르는 자리 44).
/// 칸마다 `isSelected` 특성을 달아 화면 읽기에 고른 칸이 읽힌다. `fillsWidth`면 칸이 폭을 나눠 갖고 아니면 글자 폭이다
struct DearbySegmentedControl<Value: Hashable, Label: View>: View {
  let values: [Value]
  @Binding var selection: Value
  var fillsWidth = true
  @ViewBuilder let label: (Value) -> Label

  var body: some View {
    HStack(spacing: 0) {
      ForEach(values, id: \.self) { value in
        let isSelected = value == selection
        Button {
          selection = value
        } label: {
          label(value)
            .dearbyText(.controlLabel)
            .foregroundStyle(Color(isSelected ? .textPrimary : .textSecondary))
            .padding(.horizontal, 14)
            .frame(minWidth: 44, maxWidth: fillsWidth ? .infinity : nil, minHeight: 38)
            .background {
              if isSelected {
                Capsule()
                  .fill(Color(.control))
                  .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
              }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
    .padding(3)
    .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 44)
    .background(Color(.groupFill), in: .capsule)
    .accessibilityElement(children: .contain)
  }
}
