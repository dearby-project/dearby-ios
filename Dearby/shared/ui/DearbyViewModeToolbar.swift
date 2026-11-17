import SwiftUI

/// 내용은 같고 보여 주는 모양만 바뀌는 전환(시간표 전체의 격자 · 목록 …)의 아이콘 단추: 제목 줄(내비게이션 막대) 오른쪽에 놓는다
/// (2026-11-18 결정. 내용이 바뀌는 전환은 `DearbySegmentedControl`). 단추마다 누르는 자리 44pt, 고른 것은 청록 + 굵은 아이콘이고
/// 화면 읽기에는 이름(`격자로 보기`)과 고른 상태(`isSelected`)가 읽힌다.
/// `.toolbar { DearbyViewModeToolbar(options: [...], selection: layout) { layout = $0 } }`처럼 쓴다
struct DearbyViewModeToolbar<Value: Hashable>: ToolbarContent {
  struct Option {
    let value: Value
    /// SF Symbol
    let systemImage: String
    /// 화면 읽기 이름: `격자로 보기`
    let label: String
  }

  let options: [Option]
  let selection: Value
  let select: (Value) -> Void

  var body: some ToolbarContent {
    ToolbarItemGroup(placement: .topBarTrailing) {
      ForEach(options.indices, id: \.self) { index in
        let option = options[index]
        let isSelected = option.value == selection
        Button {
          select(option.value)
        } label: {
          Image(systemName: option.systemImage)
            .font(.body.weight(isSelected ? .bold : .regular))
            .foregroundStyle(isSelected ? Color.accentColor : Color(.textSecondary))
            .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(option.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
  }
}
