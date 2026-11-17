import UIKit

/// SwiftUI의 글꼴 지정이 닿지 않는 시스템 부품의 글꼴을 Pretendard로 바꾼다. 앱이 시작할 때 한 번 부른다.
/// 크기는 시스템 값 그대로다(분할 전환 13, 탭 막대 라벨 10, 가운데 제목 · 검색 막대 17).
/// 시스템 알림창 · 확인 대화상자 · 길게 눌러 나오는 메뉴 · 상태 표시줄 · 앱 아이콘 배지는 바꿀 수 없어 시스템 글꼴이다.
/// 툴바의 글자 버튼은 이 방법이 닿지 않아 `DearbyToolbarLabel`로 그린다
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
    // 가운데 제목(`navigationTitle`)과 검색 막대(`searchable`)의 입력 글자 · 안내 글
    if let title = UIFont(name: "Pretendard-SemiBold", size: 17) {
      UINavigationBar.appearance().titleTextAttributes = [.font: title]
    }
    if let input = UIFont(name: "Pretendard-Regular", size: 17) {
      UISearchTextField.appearance().font = input
    }
  }
}
