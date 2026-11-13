import SwiftUI

extension View {
  /// 설정류 목록의 틀(시안 ㉗-h): inset 묶음, 바탕은 화면 바탕. 묶음 안 줄의 면은 `dearbyRowSurface()`를 각 `Section`에 붙인다
  func dearbyInsetList() -> some View {
    self
      .listStyle(.insetGrouped)
      .scrollContentBackground(.hidden)
      .background(Color(.screenBackground))
      .font(.dearby(.body))
  }

  /// 묶음 안 줄의 면(시안 `--fill`, 다크 `#1A1D1F`인 Surface). 줄 누름 표시는 목록의 기본을 그대로 쓴다
  func dearbyRowSurface() -> some View {
    listRowBackground(Color(.surface))
  }

  /// 시트 아래에 붙는 청록 캡슐 CTA 한 개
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

/// 아래에 붙는 청록 캡슐 버튼. 있다가 없다가 하는 버튼은 `safeAreaInset` 안에서 이 버튼만 조건부로 둔다
/// (`dearbyBottomCTA`를 조건부로 붙이면 화면 본문의 정체성이 바뀐다)
struct DearbyBottomCTAButton: View {
  let title: String
  var isEnabled = true
  /// `false`면 화면 좌우 여백과 아래 여백을 붙이지 않는다(다른 버튼과 한 줄에 놓을 때 부르는 쪽이 여백을 준다)
  var insetsToScreen = true
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(title)
        .font(.dearby(.headline))
        .frame(maxWidth: .infinity, minHeight: 34)
    }
    .buttonStyle(.borderedProminent)
    .buttonBorderShape(.capsule)
    .controlSize(.large)
    .tint(Color(.tealFill))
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
