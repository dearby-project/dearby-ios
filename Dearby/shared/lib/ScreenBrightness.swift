import UIKit

/// 화면 밝기를 끝까지 올렸다가 되돌린다(QR을 보여 주는 동안). 올리기 전의 밝기를 기억해 두고 `restore`가 그 값으로 돌린다.
/// 앱이 뒤로 가도 iOS가 밝기를 되돌려 주지 않으므로 부르는 쪽이 화면을 떠날 때와 앱이 비활성일 때 `restore`를 부른다
final class ScreenBrightness {
  static let shared = ScreenBrightness()

  private var original: CGFloat?

  private var screen: UIScreen? {
    UIApplication.shared.connectedScenes.lazy.compactMap { ($0 as? UIWindowScene)?.screen }.first
  }

  func boost() {
    guard original == nil, let screen else { return }
    original = screen.brightness
    screen.brightness = 1
  }

  func restore() {
    guard let original else { return }
    self.original = nil
    screen?.brightness = original
  }
}
