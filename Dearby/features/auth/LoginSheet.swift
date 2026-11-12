import AuthenticationServices
import SwiftUI

extension EnvironmentValues {
  /// 로그인 시트를 연다(시트는 루트에 하나)
  @Entry var openLogin = PresentAction {}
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
      VStack(spacing: 12) {
        if !model.disabled.contains(.apple) {
          appleButton
        }
        if let clientID = model.config.googleClientID,
          let scheme = model.config.googleCallbackScheme, !model.disabled.contains(.google)
        {
          GoogleSignInButton {
            Task {
              await model.signIn(.google, using: session, dismiss: { dismiss() }) {
                try await credentialSource.google(clientID: clientID, callbackScheme: scheme)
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
            .font(.dearby(.caption))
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
    // 시스템 시트의 유리 · 회색 바탕 대신 흰색(다크는 검은색)
    .presentationBackground(colorScheme == .dark ? Color.black : Color.white)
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
    .disabled(model.appleNonce == nil)
  }

  // MARK: 공통

  private var credentialSource: CredentialSource {
    CredentialSource(
      session: session, webAuthenticationSession: webAuthenticationSession,
      authorizationController: authorizationController, config: model.config)
  }
}
