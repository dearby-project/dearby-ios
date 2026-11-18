import SwiftUI

/// 썸네일 아래의 상태 줄(시안 `stl`, 12/700): 원 글리프 + 이름, 가운데 정렬. 원이 채워지는 정도가 진행을 뜻하고
/// 색과 함께 모양으로도 구분되어 색각 이상에서도 읽힌다(빈 원 → 반 찬 원 → 고리 + 점 → 꽉 찬 원)
struct DearbyStateGlyph: View {
  /// SF Symbol 이름: 빈 원 `circle` → 반 찬 원 `circle.lefthalf.filled` → 고리 + 점 `circle.inset.filled` → 꽉 찬 원 `circle.fill`
  let symbol: String
  let tint: Color
  let title: String
  @Environment(\.dynamicTypeSize) private var typeSize

  /// 접근성 글자 크기에서는 왼쪽 열(64)에 두지 않고 글 열 위 메타 줄로 올라가므로(`ActivityRowShell`) 말줄임 · 줄임 없이 다 보인다
  var body: some View {
    let large = typeSize.isAccessibilitySize
    HStack(alignment: .firstTextBaseline, spacing: 4) {
      Image(systemName: symbol)
        .font(.caption2)
        .accessibilityHidden(true)
      Text(title)
        .font(.dearby(.badge))
        .lineLimit(large ? nil : 1)
        .minimumScaleFactor(large ? 1 : 0.75)
        .fixedSize(horizontal: false, vertical: true)
    }
    .foregroundStyle(tint)
    .frame(maxWidth: .infinity, alignment: large ? .leading : .center)
  }
}

#Preview {
  VStack(spacing: 12) {
    DearbyStateGlyph(symbol: "circle", tint: Color(.textSecondary), title: "찜")
    DearbyStateGlyph(symbol: "circle.lefthalf.filled", tint: Color(.amber), title: "지원")
    DearbyStateGlyph(symbol: "circle.inset.filled", tint: Color(.tealFill), title: "대기 중")
    DearbyStateGlyph(symbol: "circle.fill", tint: Color(.tealFill), title: "참여 중")
    DearbyStateGlyph(symbol: "circle.fill", tint: Color(.textSecondary), title: "끝남")
  }
  .frame(width: 64)
  .padding()
}
