import AuthenticationServices
import SwiftUI

extension EnvironmentValues {
  /// 로그인 시트를 연다(시트는 루트에 하나)
  @Entry var openLogin = LoginAction { _ in }
}

/// 로그인 시트를 여는 환경 값. `openLogin()`은 열기만 하고, `openLogin { … }`은 로그인이 필요한 동작을 맡긴다:
/// 이미 로그인했으면 바로 하고, 아니면 시트를 올려 로그인한 채 시트가 닫히면 이어서 한다(로그인하지 않고 닫으면 버린다).
/// 시트가 다 닫힌 뒤에 하므로 이어 하는 동작이 다른 시트를 열어도 된다
nonisolated struct LoginAction: Sendable {
  private let action: @MainActor @Sendable ((@MainActor @Sendable () -> Void)?) -> Void

  init(_ action: @escaping @MainActor @Sendable ((@MainActor @Sendable () -> Void)?) -> Void) {
    self.action = action
  }

  @MainActor func callAsFunction() {
    action(nil)
  }

  @MainActor func callAsFunction(then next: @escaping @MainActor @Sendable () -> Void) {
    action(next)
  }
}

/// 로그인 시트: Apple · Google · 디스코드(서버 auth.md). 로그인하면 닫힌다.
/// * client id가 없는 제공자(빌드 설정)와 서버가 꺼 둔 제공자(503 `PROVIDER_DISABLED`)는 버튼을 숨긴다
/// * 사용자가 취소하면 안내하지 않는다
struct LoginSheet: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.webAuthenticationSession) private var webAuthenticationSession
  @Environment(\.authorizationController) private var authorizationController
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.dismiss) private var dismiss

  @State private var model = LoginModel()
  /// 버튼 묶음의 높이와 시트 위아래 안전 영역(제목 줄 포함). 시트를 내용 높이에 맞춘다
  @State private var contentHeight: CGFloat = 0
  @State private var safeAreaHeight: CGFloat = 0

  var body: some View {
    NavigationStack {
      // 칸 높이 44 안에 보이는 면이 40이라 보이는 간격은 12다
      VStack(spacing: 8) {
        if !model.disabled.contains(.apple) {
          appleButton
        }
        if let clientID = model.config.googleClientID, !model.disabled.contains(.google) {
          GoogleSignInButton {
            Task {
              await model.signIn(.google, using: session, dismiss: { dismiss() }) {
                try await credentialSource.google(clientID: clientID)
              }
            }
          }
        }
        if let clientID = model.config.discordClientID, !model.disabled.contains(.discord) {
          DiscordSignInButton {
            Task {
              await model.signIn(.discord, using: session, dismiss: { dismiss() }) {
                try await credentialSource.discord(clientID: clientID)
              }
            }
          }
        }
        if let errorMessage = model.errorMessage {
          Text(errorMessage)
            .dearbyText(.caption)
            .foregroundStyle(Color(.danger))
            .multilineTextAlignment(.center)
        }
      }
      .disabled(model.isBusy)
      .overlay {
        if model.isBusy { ProgressView() }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.vertical, 8)
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: {
        contentHeight = $0
      }
      .frame(maxHeight: .infinity, alignment: .top)
      .onGeometryChange(for: CGFloat.self) {
        $0.safeAreaInsets.top + $0.safeAreaInsets.bottom
      } action: {
        safeAreaHeight = $0
      }
      .dearbyLeadingTitle("로그인")
      .toolbar {
        // 좁은 화면은 아래로 쓸어 닫고, 넓은 화면(가운데 시트)에만 닫기를 둔다
        if horizontalSizeClass == .regular {
          ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) { dismiss() }.disabled(model.isBusy)
          }
        }
      }
    }
    // 높이를 재기 전에는 중간 높이로 연다
    .presentationDetents(
      contentHeight > 0 ? [.height(contentHeight + safeAreaHeight)] : [.medium]
    )
    // 시스템 시트의 유리 · 회색 바탕 대신 화면 바탕색(라이트 흰색 · 다크 #0F1112)
    .presentationBackground(Color(.screenBackground))
    .interactiveDismissDisabled(model.isBusy)
    .task(id: model.appleNonceRound) { await model.prepareAppleNonce(using: session) }
    .onChange(of: model.errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }

  private var appleButton: some View {
    SignInWithAppleButton(.continue) { request in
      model.prepareAppleRequest(request)
    } onCompletion: { result in
      model.completeApple(result, using: session) { dismiss() }
    }
    .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
    .frame(height: signInButtonHeight)
    .clipShape(.capsule)
    // 다른 두 버튼과 같은 칸 높이(시스템 버튼이라 누르는 자리는 보이는 40 그대로다)
    .frame(height: signInButtonSlotHeight)
    .disabled(model.appleNonce == nil)
  }

  // MARK: 공통

  private var credentialSource: CredentialSource {
    CredentialSource(
      session: session, webAuthenticationSession: webAuthenticationSession,
      authorizationController: authorizationController, config: model.config)
  }
}
