import SwiftUI

/// 칸을 왼쪽에서 오른쪽으로 놓다가 폭이 모자라면 다음 줄로 넘기는 배치(SwiftUI에는 줄바꿈하는 `HStack`이 없다).
/// 모든 줄을 왼쪽 끝에 맞추고 칸 사이 간격은 가로 · 세로가 같다. 칸 하나가 한 줄 폭보다 넓으면 그 폭을 제안해 안쪽 글이 줄바꿈하게 한다(큰 글씨에서 칩이 잘리지 않게)
struct WrappingHStack: Layout {
  var spacing: CGFloat = 10

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    arrange(in: proposal.width ?? .infinity, subviews: subviews).size
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let arrangement = arrange(in: bounds.width, subviews: subviews)
    for (subview, (point, proposal)) in zip(
      subviews, zip(arrangement.points, arrangement.proposals))
    {
      subview.place(
        at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: proposal)
    }
  }

  private func arrange(in width: CGFloat, subviews: Subviews) -> (
    points: [CGPoint], proposals: [ProposedViewSize], size: CGSize
  ) {
    var points: [CGPoint] = []
    var proposals: [ProposedViewSize] = []
    var x: CGFloat = 0
    var y: CGFloat = 0
    var rowHeight: CGFloat = 0
    var widest: CGFloat = 0
    for subview in subviews {
      var proposal = ProposedViewSize.unspecified
      var size = subview.sizeThatFits(proposal)
      if size.width > width, width.isFinite {
        proposal = ProposedViewSize(width: width, height: nil)
        size = subview.sizeThatFits(proposal)
      }
      if x > 0, x + size.width > width {
        x = 0
        y += rowHeight + spacing
        rowHeight = 0
      }
      points.append(CGPoint(x: x, y: y))
      proposals.append(proposal)
      x += size.width
      widest = max(widest, x)
      x += spacing
      rowHeight = max(rowHeight, size.height)
    }
    return (points, proposals, CGSize(width: widest, height: points.isEmpty ? 0 : y + rowHeight))
  }
}
