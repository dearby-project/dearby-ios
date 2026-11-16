import Observation
import UIKit

/// 기기 홈 화면에서 앱 아이콘을 길게 누르면 나오는 바로가기(계약 02 "QR 교환"의 앱 아이콘 바로가기).
/// 항목은 `Config/Info.plist`의 `UIApplicationShortcutItems`에 있고 `type`이 이 값과 같아야 한다
enum QuickAction: String {
  case qrExchange = "io.wid.dearby.qr-exchange"
}

/// 눌린 바로가기를 루트 화면이 읽을 때까지 맡아 둔다. 장면 대리자는 SwiftUI 환경 밖이라 이 한 곳을 거친다
@Observable
final class QuickActionInbox {
  static let shared = QuickActionInbox()

  var pending: QuickAction?

  /// 아는 바로가기면 맡아 두고 true
  @discardableResult
  func receive(_ item: UIApplicationShortcutItem) -> Bool {
    guard let action = QuickAction(rawValue: item.type) else { return false }
    pending = action
    return true
  }
}

/// 바로가기를 받으려고 장면 대리자를 끼운다. 그 밖의 앱 생명 주기는 SwiftUI(`DearbyApp`)가 맡는다
final class AppDelegate: NSObject, UIApplicationDelegate {
  func application(
    _ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    let configuration = UISceneConfiguration(
      name: nil, sessionRole: connectingSceneSession.role)
    configuration.delegateClass = SceneDelegate.self
    return configuration
  }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
  /// 앱이 꺼져 있다가 바로가기로 켜졌다
  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let item = connectionOptions.shortcutItem { QuickActionInbox.shared.receive(item) }
  }

  /// 앱이 켜져 있는 동안 바로가기를 눌렀다
  func windowScene(
    _ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem
  ) async -> Bool {
    QuickActionInbox.shared.receive(shortcutItem)
  }
}
