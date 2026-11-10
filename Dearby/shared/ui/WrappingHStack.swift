import SwiftUI

/// 칸을 왼쪽에서 오른쪽으로 놓다가 폭이 모자라면 다음 줄로 넘기는 배치(SwiftUI에는 줄바꿈하는 `HStack`이 없다).
/// 모든 줄을 왼쪽 끝에 맞추고 칸 사이 간격은 가로 · 세로가 같다
struct WrappingHStack: Layout {
  var spacing: CGFloat = 10

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    arrange(in: proposal.width ?? .infinity, subviews: subviews).size
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let arrangement = arrange(in: bounds.width, subviews: subviews)
    for (subview, point) in zip(subviews, arrangement.points) {
      subview.place(
        at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: .unspecified)
    }
  }

  private func arrange(in width: CGFloat, subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
    var points: [CGPoint] = []
    var x: CGFloat = 0
    var y: CGFloat = 0
    var rowHeight: CGFloat = 0
    var widest: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      if x > 0, x + size.width > width {
        x = 0
        y += rowHeight + spacing
        rowHeight = 0
      }
      points.append(CGPoint(x: x, y: y))
      x += size.width
      widest = max(widest, x)
      x += spacing
      rowHeight = max(rowHeight, size.height)
    }
    return (points, CGSize(width: widest, height: points.isEmpty ? 0 : y + rowHeight))
  }
}
