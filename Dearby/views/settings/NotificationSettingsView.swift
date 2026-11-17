import SwiftUI
import UIKit

/// 설정 › 알림(시안 ㉗-d · ㉗-d3, 서버 notification.md "알림 설정"): 맨 위에 이 기기의 알림 권한, 아래에 종류마다의 푸시 스위치.
/// * 아직 묻지 않았으면 `알림 받기`(누르면 시스템 창), 꺼져 있으면 `알림이 꺼져 있어요` · `설정 열기`
/// * 스위치는 `GET · PATCH /v1/notification-settings/me`이고 푸시만 켜고 끈다(꺼도 알림 목록에는 남는다).
///   행사 진행 중 표시(`eventInProgress`)는 Android 진행 중 알림 스위치라 iOS에는 그리지 않는다
struct NotificationSettingsView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  @State private var push = PushCenter.shared
  @State private var settings: NotificationSettings?
  @State private var loadFailed = false
  @State private var isSaving = false
  @State private var toast: ToastMessage?

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        permission
        switches
        Text("모집 시작(열리면 알림)과 명함을 주고받은 알림은 늘 보내요. 꺼도 홈의 알림 목록에는 남아요.")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.top, 12)
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 40)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("알림")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .task { await load() }
    .task { await push.refreshAuthorization() }
    // 설정 앱에서 바꾸고 돌아오면 다시 읽고, 켰으면 토큰을 올린다
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { Task { await push.sync() } }
    }
  }

  // MARK: 권한

  @ViewBuilder private var permission: some View {
    if push.isConfigured, !push.isServerDisabled {
      switch push.authorization {
      case .notDetermined:
        DearbyGroupSection {
          Button {
            Task { await push.requestAuthorizationIfNeeded() }
          } label: {
            SettingsRow(title: "알림 받기", systemImage: "bell.badge", showsChevron: true)
          }
          .buttonStyle(.dearbyPress)
          .accessibilityHint("이 기기에서 알림을 받을지 물어요")
        }
      case .denied:
        DearbyGroupSection {
          Button {
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
              openURL(url)
            }
          } label: {
            DearbyGroupRow(minHeight: 64) {
              HStack(spacing: 12) {
                Image(systemName: "bell.slash")
                  .foregroundStyle(Color(.amber))
                  .frame(width: 22)
                  .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                  Text("알림이 꺼져 있어요")
                    .dearbyText(.innerTitle)
                    .foregroundStyle(Color(.textPrimary))
                  Text("시스템 설정에서 켜면 푸시로 받아요")
                    .dearbyText(.caption)
                    .foregroundStyle(Color(.textSecondary))
                }
              }
            } trailing: {
              Text("설정 열기")
                .dearbyText(.controlLabel)
                .foregroundStyle(Color.accentColor)
            }
            .accessibilityElement(children: .combine)
          }
          .buttonStyle(.dearbyPress)
          .accessibilityHint("시스템 설정을 엽니다")
        }
      default:
        EmptyView()
      }
    }
  }

  // MARK: 스위치

  @ViewBuilder private var switches: some View {
    if let settings {
      DearbyGroupSection("모집") {
        toggleRow(
          "새 모집 알림", detail: "팔로우한 곳이 모집을 열면 알려요",
          isOn: settings.newRecruitment
        ) { NotificationSettingsPatch(newRecruitment: $0) }
      }
      DearbyGroupSection("내 활동") {
        toggleRow(
          "선발 결과 묻기", detail: "발표일에 결과를 남기도록 물어요",
          isOn: settings.stageQuestion
        ) { NotificationSettingsPatch(stageQuestion: $0) }
      }
    } else if loadFailed {
      DearbyGroupSection {
        DearbyFailureRow(message: "알림 설정을 불러오지 못했어요") {
          Task { await load() }
        }
        .padding(.vertical, 12)
      }
    } else {
      ProgressView()
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }
  }

  private func toggleRow(
    _ title: String, detail: String, isOn: Bool,
    patch: @escaping (Bool) -> NotificationSettingsPatch
  ) -> some View {
    DearbyGroupRow(minHeight: 64) {
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .dearbyText(.bodyLarge)
          .foregroundStyle(Color(.textPrimary))
        Text(detail)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .accessibilityHidden(true)
    } trailing: {
      Toggle(
        title,
        isOn: Binding(get: { isOn }, set: { value in Task { await save(patch(value)) } })
      )
      .labelsHidden()
      .disabled(isSaving)
      .accessibilityHint(detail)
    }
  }

  // MARK: 불러오기 · 저장

  private func load() async {
    loadFailed = false
    #if DEBUG
      if DebugFixtures.isOn {
        settings = DebugFixtures.decode(
          DebugFixtures.notificationSettings, as: NotificationSettings.self)
        return
      }
    #endif
    do {
      settings = try await session.send(
        APIRequest(method: .get, path: "/v1/notification-settings/me"))
    } catch {
      if settings == nil { loadFailed = true }
    }
  }

  /// 스위치를 먼저 바꿔 보이고, 서버가 받지 못하면 되돌리고 알린다
  private func save(_ patch: NotificationSettingsPatch) async {
    guard var next = settings else { return }
    let before = next
    if let value = patch.newRecruitment { next.newRecruitment = value }
    if let value = patch.stageQuestion { next.stageQuestion = value }
    settings = next
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    isSaving = true
    defer { isSaving = false }
    do {
      settings = try await session.send(
        APIRequest(method: .patch, path: "/v1/notification-settings/me", body: patch))
    } catch {
      settings = before
      toast = ToastMessage("알림 설정을 바꾸지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }
}
