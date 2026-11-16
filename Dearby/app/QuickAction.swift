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

/// 장면 대리자가 받은 유니버설 링크를 루트 화면이 읽을 때까지 맡아 둔다(앱이 꺼져 있다가 링크로 켜졌을 때 SwiftUI의
/// `onContinueUserActivity`가 불리기 전에 올 수 있다). 같은 주소가 두 길로 와도 라우터가 한 번만 연다
@Observable
final class LinkInbox {
  static let shared = LinkInbox()

  var pending: URL?

  func receive(_ activity: NSUserActivity) {
    guard activity.activityType == NSUserActivityTypeBrowsingWeb, let url = activity.webpageURL
    else { return }
    pending = url
  }
}

/// 바로가기를 받으려고 장면 대리자를 끼우고 푸시의 기기 토큰을 받는다(`PushCenter`).
/// 그 밖의 앱 생명 주기는 SwiftUI(`DearbyApp`)가 맡는다
final class AppDelegate: NSObject, UIApplicationDelegate {
  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    // 알림을 눌러 앱이 켜질 때 그 알림을 받으려면 실행이 끝나기 전에 알림 대리자를 걸어야 한다
    PushCenter.shared.configure()
    return true
  }

  func application(
    _ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    PushCenter.shared.receiveAPNsToken(deviceToken)
  }

  func application(
    _ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: any Error
  ) {
    #if DEBUG
      print("[push] APNs 등록 실패: \(error.localizedDescription)")
    #endif
  }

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
    connectionOptions.userActivities.forEach(LinkInbox.shared.receive)
  }

  /// 앱이 켜져 있는 동안 유니버설 링크로 열렸다
  func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    LinkInbox.shared.receive(userActivity)
  }

  /// 앱이 켜져 있는 동안 바로가기를 눌렀다
  func windowScene(
    _ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem
  ) async -> Bool {
    QuickActionInbox.shared.receive(shortcutItem)
  }
}
