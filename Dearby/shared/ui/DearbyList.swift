import SwiftUI

extension View {
  /// 줄을 밀어 지우는 목록(프로필 수정)의 틀: inset 묶음, 바탕은 화면 바탕. 묶음 안 줄의 면은 `dearbyRowSurface()`를 각 `Section`에 붙인다.
  /// 밀기가 없는 설정류 화면은 `List` 대신 `DearbyGroup`으로 그린다
  func dearbyInsetList() -> some View {
    self
      .listStyle(.insetGrouped)
      .dearbyForm()
      .dearbyText(.body)
  }

  /// 입력 시트의 틀(`Form`): 기본 회색 바탕을 화면 바탕으로 덮는다. 줄의 면은 `dearbyRowSurface()`가 덮는다
  func dearbyForm() -> some View {
    self
      .scrollContentBackground(.hidden)
      .background(Color(.screenBackground))
  }

  /// 목록(`Form`) 안에서 입력 칸 한 줄을 묶음 상자(`DearbyGroup`: 화면 바탕 + 가는 선)로 그린다.
  /// 회색 면 대신 선으로 칸의 경계를 낸다. 입력 글자는 웹 입력과 같은 17(`bodyLarge`)이다. 줄 구분선은 숨긴다. 좌우 8은 `insetGrouped` 줄이 모서리를 크게 깎아
  /// 상자 테두리 모서리가 잘리는 것을 피하는 여백이다
  func dearbyFieldRow() -> some View {
    DearbyGroup(isField: true) {
      self
        .dearbyText(.bodyLarge)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
    }
    .listRowInsets(EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8))
    .listRowSeparator(.hidden)
  }

  /// 묶음 안 줄의 면: 회색 채움 없이 화면 바탕과 같은 색(라이트 흰색 · 다크 검은색). 묶음 구분은 줄 사이 선과 여백이 맡는다.
  /// 줄 누름 표시는 목록의 기본을 그대로 쓴다
  func dearbyRowSurface() -> some View {
    listRowBackground(Color(.screenBackground))
  }

  /// 간결 행(시안 `row.cz`)의 위아래 여백과 줄 사이 선: 위 4 · 아래 6을 더해 목록 줄의 위아래 6과 합쳐 10 · 12가 되고,
  /// 선은 글 열(썸네일 64 + 간격 12 = 왼쪽 76)부터 시작한다. 활동 행 · 조직 행 · 프로그램 행이 같이 쓴다
  func dearbyCompactRow() -> some View {
    self
      .padding(.top, 4)
      .padding(.bottom, 6)
      .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + 76 }
  }

  /// 시트 아래에 붙는 청록 고정 CTA 한 개
  func dearbyBottomCTA(_ title: String, isEnabled: Bool, action: @escaping () -> Void)
    -> some View
  {
    safeAreaInset(edge: .bottom) {
      DearbyBottomCTAButton(title: title, isEnabled: isEnabled, action: action)
    }
  }
}

extension View {
  /// 스크롤 화면 아래에 떠 있는 고정 막대(시안 ③ "하단 CTA는 플로팅"): 띠 없이 내용만 뜨고, 본문이 그 뒤로 지나갈 때는
  /// 아래 가장자리가 부드럽게 흐려진다(`safeAreaBar`라 스크롤 가장자리 효과가 막대 자리까지 닿는다). 본문 끝은 막대 위까지 올라온다.
  /// 내용은 지금 `DearbyBottomCTAButton` 하나이고 회차 참여 막대처럼 바꿔 넣는다. 있다가 없다가 하는 내용은 이 안에서 조건부로 둔다
  func dearbyFloatingBar(@ViewBuilder _ content: () -> some View) -> some View {
    safeAreaBar(edge: .bottom, content: content)
      .scrollEdgeEffectStyle(.soft, for: .bottom)
  }
}

/// 아래에 붙는 청록 고정 CTA(웹 Button `lg`: 높이 52, 모서리 14, 라이트에서만 청록 그림자).
/// 있다가 없다가 하는 버튼은 `safeAreaInset` 안에서 이 버튼만 조건부로 둔다
/// (`dearbyBottomCTA`를 조건부로 붙이면 화면 본문의 정체성이 바뀐다)
struct DearbyBottomCTAButton: View {
  let title: String
  var isEnabled = true
  /// `false`면 화면 좌우 여백과 아래 여백을 붙이지 않는다(다른 버튼과 한 줄에 놓을 때 부르는 쪽이 여백을 준다)
  var insetsToScreen = true
  let action: () -> Void

  var body: some View {
    Button(title, action: action)
      .buttonStyle(.dearby(size: .large, fillsWidth: true))
      .disabled(!isEnabled)
      .padding(.horizontal, insetsToScreen ? DearbyMetrics.screenHorizontal : 0)
      .padding(.bottom, insetsToScreen ? 8 : 0)
  }
}

extension EdgeInsets {
  /// 목록 줄의 안쪽 여백: 좌우는 화면 여백, 위아래는 6
  static let dearbyRow = EdgeInsets(
    top: 6, leading: DearbyMetrics.screenHorizontal, bottom: 6,
    trailing: DearbyMetrics.screenHorizontal)
}
