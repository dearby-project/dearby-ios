import AuthenticationServices
import Observation
import SwiftUI

/// `LoginSheet`의 로그인 흐름: 증표 받기 · 로그인 · 실패 안내 · 꺼진 제공자 · Apple nonce.
/// 시트는 화면 환경 값(인증 브라우저 · 컨트롤러)과 닫기만 맡고, 닫기는 `dismiss`로 받는다
@Observable
final class LoginModel {
  let config = SignInProviderConfig.current
  /// 서버가 꺼 둔 제공자
  private(set) var disabled: Set<SignInProvider> = []
  private(set) var isBusy = false
  private(set) var errorMessage: String?
  /// Apple 버튼의 요청은 동기로 만들어져 nonce를 미리 받아 둔다(10분, 한 번만)
  private(set) var appleNonce: String?
  /// 진행 중인 Apple 요청에 넣은 nonce
  private var requestedAppleNonce: String?
  /// 바뀌면 Apple nonce를 새로 받는다(한 번 썼을 때, 9분이 지났을 때)
  private(set) var appleNonceRound = 0

  private static let failure = "로그인하지 못했어요. 다시 시도해 주세요"
  private static let appleNotReady = "Apple 로그인을 준비하지 못했어요"

  // MARK: Apple

  /// Apple 버튼의 요청에 nonce를 넣는다
  func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
    request.requestedScopes = [.fullName, .email]
    // 서버 문서대로 해시하지 않고 그대로 넣는다
    request.nonce = appleNonce
    requestedAppleNonce = appleNonce
  }

  /// Apple 버튼의 결과를 받는다. 그사이 9분이 지나 새 nonce를 받았어도 요청에 넣은 값을 보낸다
  func completeApple(
    _ result: Result<ASAuthorization, any Error>, using session: SessionStore,
    dismiss: @escaping () -> Void
  ) {
    let nonce = requestedAppleNonce
    requestedAppleNonce = nil
    appleNonceRound += 1
    switch result {
    case .failure(let error):
      if (error as? ASAuthorizationError)?.code != .canceled { showFailure() }
    case .success(let authorization):
      guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
        let nonce, let signInCredential = SignInCredential.apple(credential, nonce: nonce)
      else { return showFailure() }
      Task { await signIn(.apple, using: session, dismiss: dismiss) { signInCredential } }
    }
  }

  /// nonce를 받고 9분 뒤 다시 받는다. 받지 못하면 안내를 두고 10초 뒤 다시 해 본다(서버가 꺼 두었으면 버튼을 숨기고 멈춘다)
  func prepareAppleNonce(using session: SessionStore) async {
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

  // MARK: 공통

  /// 로그인 한 번: 하는 동안 버튼을 막고, 증표를 받아 로그인하면 닫고, 실패하면 안내한다
  func signIn(
    _ provider: SignInProvider, using session: SessionStore, dismiss: () -> Void,
    credential: () async throws -> SignInCredential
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
}
