import Foundation
import Observation

/// 연결된 로그인 목록과 연결 · 해제(서버 auth.md "내 계정").
/// 화면이 `SessionStore`를 넘겨 부르고, 묻는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다.
/// 연결 · 해제가 끝나면 목록을 다시 불러온다(디스코드는 프로필 연락처에도 영향이 있어 부르는 쪽이 프로필도 다시 묻는다)
@Observable
final class IdentityStore {
  enum Status: Equatable {
    case loading
    case loaded([Identity])
    case failed
  }

  private(set) var status: Status = .loading

  /// 목록을 다시 묻는다. 이미 보이는 목록은 실패해도 그대로 둔다
  @discardableResult
  func load(using session: SessionStore) async -> Bool {
    guard let userID = session.userID else { return false }
    do {
      let list: IdentityList = try await session.send(
        APIRequest(method: .get, path: "/v1/identities/me"))
      if session.userID == userID { status = .loaded(list.items) }
      return true
    } catch is CancellationError {
    } catch {
      if session.userID == userID, case .loaded = status {} else { status = .failed }
    }
    return false
  }

  /// 제공자 증표로 연결한다(로그인과 같은 본문). 이미 연결된 계정이면 서버가 정보만 새로 한다
  func link(_ credential: SignInCredential, using session: SessionStore) async throws {
    try await session.send(
      APIRequest(
        method: .post, path: "/v1/identities/\(credential.provider.rawValue)",
        body: credential.body))
    // 연결은 됐는데 목록을 못 받았으면 낡은 목록을 두지 않고 다시 불러오기를 보인다
    if await !load(using: session) { status = .failed }
  }

  /// 연결을 끊는다. 마지막 로그인 수단이면 서버가 409 `LAST_SIGN_IN_METHOD`, 이미 끊겼으면 404
  func unlink(_ provider: SignInProvider, using session: SessionStore) async throws {
    try await session.send(
      APIRequest(method: .delete, path: "/v1/identities/\(provider.rawValue)"))
    // 끊은 연결은 목록을 못 받아도 바로 뺀다
    if case .loaded(let items) = status {
      status = .loaded(items.filter { $0.signInProvider != provider })
    }
    await load(using: session)
  }
}
