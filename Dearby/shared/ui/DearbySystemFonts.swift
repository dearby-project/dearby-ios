import UIKit

/// SwiftUI의 글꼴 지정이 닿지 않는 시스템 부품(분할 전환, 탭 막대 라벨)의 글꼴을 Pretendard로 바꾼다. 앱이 시작할 때 한 번 부른다.
/// 크기는 시스템 값 그대로다(분할 전환 13, 탭 막대 라벨 10). 시스템 알림창 · 확인 대화상자 · 길게 눌러 나오는 메뉴는 바꿀 수 없어 시스템 글꼴이다
enum DearbySystemFonts {
  static func apply() {
    if let regular = UIFont(name: "Pretendard-Regular", size: 13),
      let semibold = UIFont(name: "Pretendard-SemiBold", size: 13)
    {
      let segmented = UISegmentedControl.appearance()
      segmented.setTitleTextAttributes([.font: regular], for: .normal)
      segmented.setTitleTextAttributes([.font: semibold], for: .selected)
    }
    if let label = UIFont(name: "Pretendard-SemiBold", size: 10) {
      let item = UITabBarItem.appearance()
      for state in [UIControl.State.normal, .selected] {
        item.setTitleTextAttributes([.font: label], for: state)
      }
    }
  }
}
