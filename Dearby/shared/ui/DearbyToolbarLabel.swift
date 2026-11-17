import SwiftUI

/// 툴바의 글자 버튼 이름(`취소` · `완료` · `나중에`)을 Pretendard로 그린다. 툴바 항목은 글자만 든 `Button("취소")`나 `Text`의 글꼴 지정을 받지 않고
/// 시스템 글꼴로 그려서(2026-11-17 시뮬레이터에서 확인), 글자 둘레에 여백이 있는 뷰로 만들어 글꼴이 닿게 한다.
/// `Button { … } label: { DearbyToolbarLabel("취소") }`처럼 쓴다
struct DearbyToolbarLabel: View {
  let title: String

  init(_ title: String) {
    self.title = title
  }

  var body: some View {
    Text(title)
      .font(.dearby(.bodyLarge))
      .padding(.horizontal, 2)
  }
}
