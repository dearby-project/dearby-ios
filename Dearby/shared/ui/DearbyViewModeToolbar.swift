import SwiftUI

/// 보기 전환 단추 하나의 정의: 값 · SF Symbol · 화면 읽기 이름
struct DearbyViewModeOption<Value: Hashable> {
  let value: Value
  /// SF Symbol
  let systemImage: String
  /// 화면 읽기 이름: `격자로 보기`
  let label: String
}

/// 아이콘 단추 줄 본체(내비게이션 막대 · 카드 제목 줄 어디에든 놓는다): 단추마다 누르는 자리 44pt, 고른 것은 청록 + 굵은 아이콘이고
/// 화면 읽기에는 이름(`격자로 보기`)과 고른 상태(`isSelected`)가 읽힌다
struct DearbyViewModeButtons<Value: Hashable>: View {
  let options: [DearbyViewModeOption<Value>]
  let selection: Value
  let select: (Value) -> Void

  var body: some View {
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
          .contentShape(.rect)
      }
      .accessibilityLabel(option.label)
      .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
  }
}

/// 내용은 같고 보여 주는 모양만 바뀌는 전환(시간표 전체의 격자 · 목록 …)의 아이콘 단추: 제목 줄(내비게이션 막대) 오른쪽에 놓는다
/// (2026-11-18 결정. 내용이 바뀌는 전환은 `DearbySegmentedControl`). 단추 모양은 `DearbyViewModeButtons`이고
/// 카드 제목 줄에서는 그것을 직접 쓴다(활동 상세 일정 카드의 달력 · 목록).
/// `.toolbar { DearbyViewModeToolbar(options: [...], selection: layout) { layout = $0 } }`처럼 쓴다
struct DearbyViewModeToolbar<Value: Hashable>: ToolbarContent {
  typealias Option = DearbyViewModeOption<Value>

  let options: [Option]
  let selection: Value
  let select: (Value) -> Void

  var body: some ToolbarContent {
    ToolbarItemGroup(placement: .topBarTrailing) {
      DearbyViewModeButtons(options: options, selection: selection, select: select)
    }
  }
}
