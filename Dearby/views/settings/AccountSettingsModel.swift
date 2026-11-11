import Observation
import SwiftUI

/// `AccountSettingsView`의 연결된 로그인 목록 · 연결 · 해제 · 계정 삭제 흐름.
/// 확인 대화상자와 핸들 시트 열림은 화면 상태라 화면이 맡는다
@Observable
final class AccountSettingsModel {
  struct Notice {
    let title: String
    let message: String
  }

  private(set) var identities = IdentityStore()
  /// 이 화면 동안 서버가 꺼 둔 것으로 알게 된 제공자(503 `PROVIDER_DISABLED`)
  private(set) var disabled: Set<SignInProvider> = []
  private(set) var isBusy = false
  var notice: Notice?

  private static let linkFailure = "연결하지 못했어요. 다시 시도해 주세요"
  private static let retry = "잠시 뒤 다시 시도해 주세요"

  func load(using session: SessionStore) async {
    await identities.load(using: session)
  }

  /// client id가 없는 제공자와 서버가 꺼 둔 제공자는 숨긴다
  func canLink(_ provider: SignInProvider, source: CredentialSource) -> Bool {
    source.isConfigured(provider) && !disabled.contains(provider)
  }

  func link(
    _ provider: SignInProvider, source: CredentialSource, session: SessionStore,
    profile: MyProfileStore
  ) async {
    isBusy = true
    defer { isBusy = false }
    do {
      let credential = try await source.credential(for: provider)
      try await identities.link(credential, using: session)
      // 디스코드는 프로필 연락처에도 나타난다
      await profile.load()
    } catch OAuthError.cancelled, is CancellationError, SessionError.signedOut {
    } catch let error as APIError {
      switch (error.status, error.code) {
      case (503, "PROVIDER_DISABLED"):
        disabled.insert(provider)
        show("연결하지 못했어요", error.detail ?? "지금은 이 방법으로 연결할 수 없어요")
      case (409, _):
        // PROVIDER_ALREADY_LINKED는 목록이 낡았다는 뜻이다
        await load(using: session)
        show("연결하지 못했어요", error.detail ?? "이미 연결된 로그인이에요")
      default:
        show("연결하지 못했어요", error.detail ?? Self.linkFailure)
      }
    } catch {
      show("연결하지 못했어요", Self.linkFailure)
    }
  }

  func unlink(_ provider: SignInProvider, session: SessionStore, profile: MyProfileStore) async {
    isBusy = true
    defer { isBusy = false }
    do {
      try await identities.unlink(provider, using: session)
      await profile.load()
    } catch is CancellationError {
    } catch SessionError.signedOut {
    } catch let error as APIError {
      switch (error.status, error.code) {
      case (409, "LAST_SIGN_IN_METHOD"):
        await load(using: session)
        show("해제하지 못했어요", "유일한 로그인 수단이라 해제할 수 없어요. 다른 로그인 수단을 먼저 연결해 주세요")
      case (404, _):
        // 이미 끊겨 있다
        await load(using: session)
      default:
        show("해제하지 못했어요", error.detail ?? Self.retry)
      }
    } catch {
      show("해제하지 못했어요", Self.retry)
    }
  }

  func deleteAccount(session: SessionStore) async {
    isBusy = true
    defer { isBusy = false }
    do {
      // 성공하면 로그아웃되어 이 화면이 사라진다
      try await session.deleteAccount()
    } catch is CancellationError {
    } catch let error as APIError {
      show("계정을 삭제하지 못했어요", error.detail ?? Self.retry)
    } catch {
      show("계정을 삭제하지 못했어요", Self.retry)
    }
  }

  private func show(_ title: String, _ message: String) {
    notice = Notice(title: title, message: message)
  }
}
