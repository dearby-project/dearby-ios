import SwiftUI

/// 행동 줄의 칸을 두 칸씩 줄로 놓는다(웹 행동 타일 줄의 두 칸 격자와 같다): 폭은 똑같이 나누고 같은 줄 칸은 높이를 큰 칸에 맞춘다.
/// 칸이 홀수면 마지막 줄은 한 칸이 반 폭으로 남는다. 큰 글씨로 칸이 커져도 줄이 늘어날 뿐 칸이 좁아지지 않는다
struct DearbyTileGrid: Layout {
  var spacing: CGFloat = 10

  private func columnWidth(_ proposal: ProposedViewSize) -> CGFloat {
    ((proposal.width ?? 320) - spacing) / 2
  }

  private func rowHeights(_ subviews: Subviews, width: CGFloat) -> [CGFloat] {
    stride(from: 0, to: subviews.count, by: 2).map { start in
      subviews[start..<min(start + 2, subviews.count)]
        .map { $0.sizeThatFits(.init(width: width, height: nil)).height }.max() ?? 0
    }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let heights = rowHeights(subviews, width: columnWidth(proposal))
    let total = heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0))
    return CGSize(width: proposal.width ?? 320, height: total)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let width = columnWidth(.init(width: bounds.width, height: nil))
    let heights = rowHeights(subviews, width: width)
    var y = bounds.minY
    for (row, height) in heights.enumerated() {
      for column in 0..<2 {
        let index = row * 2 + column
        guard index < subviews.count else { break }
        subviews[index].place(
          at: CGPoint(x: bounds.minX + CGFloat(column) * (width + spacing), y: y),
          anchor: .topLeading, proposal: .init(width: width, height: height))
      }
      y += height + spacing
    }
  }
}
