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

/// 아래에 붙는 청록 캡슐 버튼. 있다가 없다가 하는 버튼은 `safeAreaInset` 안에서 이 버튼만 조건부로 둔다
/// (`dearbyBottomCTA`를 조건부로 붙이면 화면 본문의 정체성이 바뀐다)
struct DearbyBottomCTAButton: View {
  let title: String
  var isEnabled = true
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
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.bottom, 8)
  }
}

extension EdgeInsets {
  /// 목록 줄의 안쪽 여백: 좌우는 화면 여백, 위아래는 6
  static let dearbyRow = EdgeInsets(
    top: 6, leading: DearbyMetrics.screenHorizontal, bottom: 6,
    trailing: DearbyMetrics.screenHorizontal)
}
