import FirebaseCore
import FirebaseMessaging
import Foundation
import Observation
import UIKit
import UserNotifications

/// 푸시(서버 notification.md "기기 토큰" · "클라이언트가 할 일 › iOS"). 서버는 FCM으로 보내고 FCM이 APNs로 넘기므로
/// 앱은 Firebase Messaging이 준 등록 토큰을 `POST /v1/push-tokens {token, platform: "IOS"}`로 올린다.
/// * Firebase 설정(`GoogleService-Info.plist`)이 앱에 없으면 푸시를 쓰지 않는다(알림 목록은 된다). 권한도 묻지 않는다
/// * 권한은 알림이 필요한 동작 직후에 묻는다: "열리면 알림"을 처음 걸었을 때, 설정 › 알림의 `알림 받기`
/// * 권한이 있으면 앱을 켤 때마다(로그인했으면) 토큰을 올린다. 같은 토큰을 다시 올려도 서버는 같은 행을 둔다
/// * 로그아웃하기 전에 `DELETE /v1/push-tokens/{id}`로 지운다. 권한이 꺼졌으면 다음에 켤 때 지운다
/// * 시스템 알림을 누르면 `pendingTap`에 맡기고 루트가 열 곳으로 보낸다
@Observable
final class PushCenter: NSObject {
  static let shared = PushCenter()

  /// 시스템 알림 권한(설정 › 알림이 보인다)
  private(set) var authorization: UNAuthorizationStatus = .notDetermined
  /// Firebase 설정이 들어 있어 푸시를 받을 수 있다
  private(set) var isConfigured = false
  /// 서버가 푸시를 꺼 두었다(503 `PROVIDER_DISABLED`). 알림 받기를 숨긴다
  private(set) var isServerDisabled = false
  /// 눌린 시스템 알림. 루트가 읽어 열고 비운다
  var pendingTap: PushPayload?
  /// 앱이 앞에 있는 동안 알림이 온 횟수. 종 배지가 이것이 바뀌면 다시 센다
  private(set) var receivedCount = 0

  @ObservationIgnored private var fcmToken: String?
  @ObservationIgnored private weak var session: SessionStore?
  /// 이번 실행에서 서버에 올린 토큰과 사용자(같은 것을 거듭 올리지 않는다)
  @ObservationIgnored private var uploaded: (userID: String, token: String)?

  /// 서버가 준 기기 토큰 행의 id(토큰 값이 아니다). 로그아웃할 때 지우는 주소에 쓴다
  private static let tokenIDKey = "dearby-push-token-id"

  var isAllowed: Bool {
    switch authorization {
    case .authorized, .provisional, .ephemeral: true
    default: false
    }
  }

  /// 앱이 켜질 때 한 번(`AppDelegate`). 알림 대리자를 걸고, Firebase 설정이 있으면 Messaging을 켠다
  func configure() {
    UNUserNotificationCenter.current().delegate = self
    // 선발 결과 묻기의 행동 버튼(서버 notification.md: 카테고리 `STAGE_QUESTION`, 행동 `PASSED` · `FAILED`)
    UNUserNotificationCenter.current().setNotificationCategories([
      UNNotificationCategory(
        identifier: "STAGE_QUESTION",
        actions: [
          UNNotificationAction(identifier: "PASSED", title: "통과", options: [.foreground]),
          UNNotificationAction(identifier: "FAILED", title: "탈락", options: [.foreground]),
        ], intentIdentifiers: [])
    ])
    #if DEBUG
      if DebugFixtures.isOn {
        isConfigured = true
        authorization = DebugFixtures.value("PUSH") == "denied" ? .denied : .authorized
        return
      }
    #endif
    guard let path = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist"),
      let options = FirebaseOptions(contentsOfFile: path)
    else { return }
    FirebaseApp.configure(options: options)
    Messaging.messaging().delegate = self
    isConfigured = true
    Task {
      await refreshAuthorization()
      if isAllowed { UIApplication.shared.registerForRemoteNotifications() }
    }
  }

  /// 루트가 세션을 건넨다. 로그인 · 로그아웃마다 부른다
  func attach(_ session: SessionStore) async {
    self.session = session
    if session.userID == nil { forget() }
    await sync()
  }

  /// 시스템 설정에서 바꾸고 돌아왔을 때 등
  func refreshAuthorization() async {
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    authorization = await UNUserNotificationCenter.current().notificationSettings()
      .authorizationStatus
  }

  /// 알림이 필요한 동작 직후에 부른다. 아직 묻지 않았으면 시스템 창으로 묻고, 허용하면 등록한다.
  /// 이미 정했으면(허용 · 거절) 아무것도 묻지 않는다
  func requestAuthorizationIfNeeded() async {
    guard isConfigured, !isServerDisabled else { return }
    await refreshAuthorization()
    guard authorization == .notDetermined else { return }
    _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [
      .alert, .sound, .badge,
    ])
    await refreshAuthorization()
    if isAllowed { UIApplication.shared.registerForRemoteNotifications() }
    await sync()
  }

  /// APNs가 기기 토큰을 줬다(`AppDelegate`). Firebase가 이것으로 FCM 등록 토큰을 만든다
  func receiveAPNsToken(_ token: Data) {
    guard isConfigured else { return }
    Messaging.messaging().apnsToken = token
  }

  /// 로그인했고 권한이 있으면 토큰을 올린다. 권한이 꺼졌으면 서버의 토큰을 지운다
  func sync() async {
    guard isConfigured, let session, let userID = session.userID else { return }
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    await refreshAuthorization()
    guard isAllowed else {
      // 보이지 않는 알림이 서버에서 쌓이지 않게 지운다(서버 notification.md "페이로드"의 한계)
      await removeServerToken(using: session)
      return
    }
    guard let token = fcmToken else { return }
    if let uploaded, uploaded.userID == userID, uploaded.token == token { return }
    do {
      let registered: PushTokenRegistration = try await session.send(
        APIRequest(
          method: .post, path: "/v1/push-tokens",
          body: PushTokenBody(token: token, platform: "IOS")))
      guard session.userID == userID else { return }
      UserDefaults.standard.set(registered.id, forKey: Self.tokenIDKey)
      uploaded = (userID, token)
      isServerDisabled = false
    } catch let error as APIError where error.code == "PROVIDER_DISABLED" {
      isServerDisabled = true
    } catch {
      // 다음에 켤 때 다시 올린다
    }
  }

  /// 로그아웃하기 전에 이 기기의 토큰을 서버에서 지운다. 로그아웃이 늦어지지 않게 3초까지만 기다린다
  func unregister(using session: SessionStore) async {
    await removeServerToken(using: session)
  }

  /// 세션이 끝났다(탈퇴, refresh 거절). 서버에 물을 수 없으니 이 기기의 기록만 지운다(탈퇴한 계정의 토큰은 서버가 지운다)
  func forget() {
    UserDefaults.standard.removeObject(forKey: Self.tokenIDKey)
    uploaded = nil
  }

  private func removeServerToken(using session: SessionStore) async {
    guard let id = UserDefaults.standard.string(forKey: Self.tokenIDKey) else { return }
    #if DEBUG
      if DebugFixtures.isOn { return forget() }
    #endif
    if session.userID != nil {
      await withTaskGroup(of: Void.self) { group in
        group.addTask {
          try? await session.send(APIRequest(method: .delete, path: "/v1/push-tokens/\(id)"))
        }
        group.addTask { try? await Task.sleep(for: .seconds(3)) }
        await group.next()
        group.cancelAll()
      }
    }
    forget()
  }

  private func receiveFCMToken(_ token: String?) {
    fcmToken = token
    Task { await sync() }
  }

  fileprivate func present(_ payload: PushPayload) {
    pendingTap = payload
  }

  fileprivate func noteReceived() {
    receivedCount += 1
  }
}

extension PushCenter: MessagingDelegate {
  /// 처음 받을 때와 토큰이 바뀔 때 불린다
  nonisolated func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?)
  {
    Task { @MainActor in PushCenter.shared.receiveFCMToken(fcmToken) }
  }
}

extension PushCenter: UNUserNotificationCenterDelegate {
  /// 앱이 앞에 있어도 시스템 알림을 띄우고 종 배지를 다시 센다
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    await MainActor.run { PushCenter.shared.noteReceived() }
    return [.banner, .list, .sound]
  }

  /// 시스템 알림을 눌렀다
  nonisolated func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
  ) async {
    let action =
      response.actionIdentifier == UNNotificationDefaultActionIdentifier
      ? nil : response.actionIdentifier
    let payload = PushPayload(
      userInfo: response.notification.request.content.userInfo, action: action)
    await MainActor.run { PushCenter.shared.present(payload) }
  }
}

nonisolated private struct PushTokenBody: Encodable, Sendable {
  let token: String
  let platform: String
}

nonisolated private struct PushTokenRegistration: Decodable, Sendable {
  let id: String
}
