import SwiftUI

/// 비어 있는 묶음의 표시(웹 디자인 시스템 Empty): 56 민트 원 안의 26 아이콘(민트 위 청록) 아래에 17/600 글을 가운데에 둔다.
/// 설명 줄과 버튼은 없다. 큰 글씨에서는 원과 아이콘이 함께 커진다
struct DearbyEmptyLine: View {
  let text: String
  let systemImage: String
  @ScaledMetric(relativeTo: .headline) private var circleSize: CGFloat = 56
  @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 26

  var body: some View {
    VStack(spacing: 12) {
      Image(systemName: systemImage)
        .font(.system(size: iconSize))
        .foregroundStyle(Color(.mintForeground))
        .frame(width: circleSize, height: circleSize)
        .background(Color(.tealSoft), in: .circle)
        .accessibilityHidden(true)
      Text(text)
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .multilineTextAlignment(.center)
    }
    .padding(.vertical, 24)
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
  }
}
