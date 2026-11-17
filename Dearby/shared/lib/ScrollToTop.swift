import UIKit

/// 탭 막대에서 이미 고른 탭을 다시 누르면 그 탭의 스크롤을 맨 위로 올린다(iOS 관례). SwiftUI `List` · `ScrollView`는 밖에서 스크롤 위치를 받을 길이 없어
/// 맨 앞 창에서 화면에 가장 크게 보이는 `UIScrollView`를 찾아 올린다
enum ScrollToTop {
  @MainActor
  static func perform() {
    guard
      let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .flatMap(\.windows).first(where: \.isKeyWindow)
    else { return }
    var best: (view: UIScrollView, area: CGFloat)?
    func visit(_ view: UIView) {
      if let scroll = view as? UIScrollView, !scroll.isHidden, scroll.alpha > 0.01 {
        let frame = scroll.convert(scroll.bounds, to: window).intersection(window.bounds)
        let area = max(frame.width, 0) * max(frame.height, 0)
        // 가로로만 밀리는 칩 줄 같은 것은 빼고 세로로 밀리는 가장 큰 것을 고른다
        if scroll.contentSize.height > scroll.bounds.height + 1, area > (best?.area ?? 0) {
          best = (scroll, area)
        }
      }
      view.subviews.forEach(visit)
    }
    visit(window)
    guard let scroll = best?.view else { return }
    scroll.setContentOffset(
      CGPoint(x: scroll.contentOffset.x, y: -scroll.adjustedContentInset.top), animated: true)
  }
}
