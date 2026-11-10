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
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.dismiss) private var dismiss

  private let config = SignInProviderConfig.current
  /// 서버가 꺼 둔 제공자
  @State private var disabled: Set<SignInProvider> = []
  @State private var isBusy = false
  @State private var errorMessage: String?
  /// Apple 버튼의 요청은 동기로 만들어져 nonce를 미리 받아 둔다(10분, 한 번만)
  @State private var appleNonce: String?
  /// 진행 중인 Apple 요청에 넣은 nonce
  @State private var requestedAppleNonce: String?
  /// 바뀌면 Apple nonce를 새로 받는다(한 번 썼을 때, 9분이 지났을 때)
  @State private var appleNonceRound = 0

  var body: some View {
    NavigationStack {
      VStack(spacing: 12) {
        if !disabled.contains(.apple) {
          appleButton
        }
        if let clientID = config.googleClientID, let scheme = config.googleCallbackScheme,
          !disabled.contains(.google)
        {
          GoogleSignInButton {
            Task {
              await signIn(.google) {
                try await googleCredential(clientID: clientID, callbackScheme: scheme)
              }
            }
          }
        }
        if let clientID = config.discordClientID, !disabled.contains(.discord) {
          DiscordSignInButton {
            Task { await signIn(.discord) { try await discordCredential(clientID: clientID) } }
          }
        }
        if let errorMessage {
          Text(errorMessage)
            .font(.dearby(.caption))
            .foregroundStyle(Color(.danger))
            .multilineTextAlignment(.center)
        }
      }
      .disabled(isBusy)
      .overlay {
        if isBusy { ProgressView() }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.top, 8)
      .frame(maxHeight: .infinity, alignment: .top)
      .navigationTitle("로그인")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        // 좁은 화면은 아래로 쓸어 닫고, 넓은 화면(가운데 시트)에만 닫기를 둔다
        if horizontalSizeClass == .regular {
          ToolbarItem(placement: .cancellationAction) {
            Button(role: .close) { dismiss() }.disabled(isBusy)
          }
        }
      }
    }
    .presentationDetents([.medium])
    .interactiveDismissDisabled(isBusy)
    .task(id: appleNonceRound) { await prepareAppleNonce() }
    .onChange(of: errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }

  // MARK: Apple

  private var appleButton: some View {
    SignInWithAppleButton(.continue) { request in
      request.requestedScopes = [.fullName, .email]
      // 서버 문서대로 해시하지 않고 그대로 넣는다
      request.nonce = appleNonce
      requestedAppleNonce = appleNonce
    } onCompletion: { result in
      // 그사이 9분이 지나 새 nonce를 받았어도 요청에 넣은 값을 보낸다
      let nonce = requestedAppleNonce
      requestedAppleNonce = nil
      appleNonceRound += 1
      finishApple(result, nonce: nonce)
    }
    .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
    .frame(height: signInButtonHeight)
    .clipShape(.capsule)
    .disabled(appleNonce == nil)
  }

  /// nonce를 받고 9분 뒤 다시 받는다. 받지 못하면 안내를 두고 10초 뒤 다시 해 본다(서버가 꺼 두었으면 버튼을 숨기고 멈춘다)
  private func prepareAppleNonce() async {
    appleNonce = nil
    let wait: Duration
    do {
      appleNonce = try await session.nonce(for: .apple)
      if errorMessage == Self.appleNotReady { errorMessage = nil }
      wait = .seconds(9 * 60)
    } catch let error as APIError where error.code == "PROVIDER_DISABLED" {
      return handle(error, provider: .apple)
    } catch {
      if Task.isCancelled { return }
      errorMessage = Self.appleNotReady
      wait = .seconds(10)
    }
    try? await Task.sleep(for: wait)
    if !Task.isCancelled { appleNonceRound += 1 }
  }

  private func finishApple(_ result: Result<ASAuthorization, any Error>, nonce: String?) {
    switch result {
    case .failure(let error):
      if (error as? ASAuthorizationError)?.code != .canceled { showFailure() }
    case .success(let authorization):
      guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
        let idToken = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }),
        let nonce
      else { return showFailure() }
      let code = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
      // 이름은 첫 인가 때만 온다
      let displayName = credential.fullName
        .map { PersonNameComponentsFormatter.localizedString(from: $0, style: .default) }
        .flatMap { $0.isEmpty ? nil : $0 }
      Task {
        await signIn(.apple) {
          .apple(idToken: idToken, nonce: nonce, code: code, displayName: displayName)
        }
      }
    }
  }

  // MARK: Google · 디스코드(브라우저)

  // 증표를 받는 데까지만 하고 로그인은 `signIn`이 한다(연결 추가도 같은 증표를 쓴다, auth.md "연결")
  private func googleCredential(clientID: String, callbackScheme: String) async throws
    -> SignInCredential
  {
    let nonce = try await session.nonce(for: .google)
    let authorization = GoogleWebSignIn.authorization(
      clientID: clientID, callbackScheme: callbackScheme, nonce: nonce)
    let code = try await authorize(authorization)
    let idToken = try await GoogleWebSignIn.idToken(
      code: code, authorization: authorization, clientID: clientID)
    return .google(idToken: idToken, nonce: nonce)
  }

  private func discordCredential(clientID: String) async throws -> SignInCredential {
    let authorization = DiscordWebSignIn.authorization(clientID: clientID)
    let code = try await authorize(authorization)
    return .discord(
      code: code, codeVerifier: authorization.codeVerifier,
      redirectURI: authorization.redirectURI)
  }

  /// 인가 주소를 시스템 인증 브라우저로 열고 돌아온 주소에서 인가 코드를 꺼낸다
  private func authorize(_ authorization: OAuthAuthorization) async throws -> String {
    let callback: URL
    do {
      callback = try await webAuthenticationSession.authenticate(
        using: authorization.url, callback: .customScheme(authorization.callbackScheme),
        preferredBrowserSession: nil, additionalHeaderFields: [:])
    } catch ASWebAuthenticationSessionError.canceledLogin {
      throw OAuthError.cancelled
    }
    return try authorization.code(from: callback)
  }

  // MARK: 공통

  /// 로그인 한 번: 하는 동안 버튼을 막고, 증표를 받아 로그인하면 닫고, 실패하면 안내한다
  private func signIn(
    _ provider: SignInProvider, credential: () async throws -> SignInCredential
  ) async {
    isBusy = true
    errorMessage = nil
    defer { isBusy = false }
    do {
      try await session.signIn(credential())
      dismiss()
    } catch {
      handle(error, provider: provider)
    }
  }

  private func handle(_ error: any Error, provider: SignInProvider) {
    switch error {
    case OAuthError.cancelled, is CancellationError:
      break
    case let error as APIError where error.code == "PROVIDER_DISABLED":
      disabled.insert(provider)
      if !hasProvider {
        errorMessage = "지금은 로그인할 수 없어요"
      } else if provider != .apple {
        // 누른 뒤에야 알게 된 경우라 버튼이 사라진 까닭을 알린다
        errorMessage = error.detail ?? "지금은 이 방법으로 로그인할 수 없어요"
      }
    case let error as APIError:
      errorMessage = error.detail ?? Self.failure
    default:
      showFailure()
    }
  }

  /// 보이는 버튼이 하나라도 있는지
  private var hasProvider: Bool {
    !disabled.contains(.apple)
      || (config.googleClientID != nil && !disabled.contains(.google))
      || (config.discordClientID != nil && !disabled.contains(.discord))
  }

  private func showFailure() {
    errorMessage = Self.failure
  }

  private static let failure = "로그인하지 못했어요. 다시 시도해 주세요"
  private static let appleNotReady = "Apple 로그인을 준비하지 못했어요"
}
