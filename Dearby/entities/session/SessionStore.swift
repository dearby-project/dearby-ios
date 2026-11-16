import Foundation
import Observation

/// 로그인 세션. 토큰 보관(키체인)과 로그인한 사용자용 호출을 한곳에서 맡는다(서버 auth.md "토큰"의 앱 동작).
/// 화면은 `APIClient`를 직접 부르지 않고 이 객체의 `send`를 거친다.
/// * access token의 수명이 다 됐으면 먼저 refresh한다. 그래도 401을 받으면 refresh를 한 번 하고 같은 요청을 한 번만 다시 보낸다
/// * 403(역할 없음)은 refresh하지 않고 그대로 던진다
/// * 여러 요청이 함께 401을 받아도 refresh는 한 번만 한다(refresh token이 회전하므로 두 번째는 401이 된다)
/// * refresh가 401이면 토큰을 지우고 로그아웃 상태가 된다. 네트워크 오류 · 5xx면 토큰을 남긴다
@Observable
final class SessionStore {
  /// 로그인한 사용자 id. nil이면 로그아웃 상태
  private(set) var userID: String?

  @ObservationIgnored private var tokens: SessionTokens?
  /// 진행 중인 refresh와 그때 보낸 refresh token. 같은 토큰으로 온 요청만 이것을 기다린다
  @ObservationIgnored private var refreshing:
    (refreshToken: String, task: Task<SessionTokens, any Error>)?
  @ObservationIgnored private let client: APIClient
  @ObservationIgnored private let keychain: SessionKeychain

  init(client: APIClient = APIClient(), keychain: SessionKeychain = SessionKeychain()) {
    self.client = client
    self.keychain = keychain
    #if DEBUG
      // 가짜 상태: 토큰 없는 가짜 사용자라 로그인한 사용자용 요청은 서버로 나가지 않는다(키체인도 읽지 않는다)
      if DebugFixtures.isOn {
        userID = DebugFixtures.userID
        return
      }
    #endif
    tokens = keychain.load()
    userID = tokens?.userID
  }

  // MARK: 로그인 · 로그아웃(토큰을 붙이지 않는 경로)

  /// 구글 · 애플 로그인에 넣을 nonce(10분, 한 번만)
  func nonce(for provider: SignInProvider) async throws -> String {
    let response: NonceResponse = try await client.send(
      APIRequest(method: .post, path: "/v1/auth/\(provider.rawValue)/nonce"))
    return response.nonce
  }

  /// 제공자 증표로 로그인한다. 처음 보는 외부 계정이면 서버가 그 자리에서 계정을 만든다
  func signIn(_ credential: SignInCredential) async throws {
    let pair: TokenPair = try await client.send(
      APIRequest(
        method: .post, path: "/v1/auth/\(credential.provider.rawValue)", body: credential.body))
    let previous = tokens
    adopt(SessionTokens(pair))
    if let previous { revoke(previous.refreshToken) }
  }

  /// 이 기기의 토큰을 먼저 지우고, 서버의 refresh token은 기다리지 않고 무효로 한다(실패해도 로그아웃은 된다)
  func signOut() {
    guard let current = tokens else { return }
    clear()
    revoke(current.refreshToken)
  }

  /// 탈퇴(`DELETE /v1/users/me`, 서버 auth.md "탈퇴"): 모든 로그인 수단이 끊기고 복구는 없다. 204를 받으면 이 기기에서도 로그아웃한다.
  /// 이미 탈퇴해 refresh가 거절되면(`signedOut`) 로그아웃은 끝난 것이라 성공으로 본다
  func deleteAccount() async throws {
    do {
      try await send(APIRequest(method: .delete, path: "/v1/users/me"))
    } catch SessionError.signedOut {
      return
    }
    signOut()
  }

  // MARK: 로그인한 사용자용 호출

  /// 본문이 있는 성공 응답을 해석한다. 로그아웃 상태면 `SessionError.signedOut`
  func send<Response: Decodable & Sendable>(
    _ request: APIRequest, as type: Response.Type = Response.self
  ) async throws -> Response {
    try await authorized(request) { try await client.send($0, as: Response.self) }
  }

  /// 본문이 없는 성공 응답(204 등)
  func send(_ request: APIRequest) async throws {
    try await authorized(request) { try await client.send($0) }
  }

  /// 본문을 해석하지 않고 그대로 받는다(파일). 로그아웃 상태면 `SessionError.signedOut`
  func sendData(_ request: APIRequest) async throws -> Data {
    try await authorized(request) { try await client.data($0) }
  }

  /// 토큰 없이 본문을 그대로 받는다(파일)
  func sendPublicData(_ request: APIRequest) async throws -> Data {
    var request = request
    request.accessToken = nil
    return try await client.data(request)
  }

  /// 로그인 없이 부르는 공개 경로(예: `GET /v1/profiles/{handle}`). 로그인한 상태여도 토큰을 붙이지 않는다:
  /// 서버는 잘못됐거나 만료된 Bearer를 붙이면 공개 경로도 401로 답하고, access token은 1분이면 만료된다
  func sendPublic<Response: Decodable & Sendable>(
    _ request: APIRequest, as type: Response.Type = Response.self
  ) async throws -> Response {
    var request = request
    request.accessToken = nil
    return try await client.send(request, as: Response.self)
  }

  private func authorized<Result: Sendable>(
    _ request: APIRequest, perform: (APIRequest) async throws -> Result
  ) async throws -> Result {
    guard var used = tokens else { throw SessionError.signedOut }
    // access token은 1분이라 쉬었다 오면 거의 늘 만료돼 있다. 401 왕복 없이 먼저 새로 받는다
    if used.shouldRenewAccessToken { used = try await refreshed(after: used) }
    var request = request
    request.accessToken = used.accessToken
    do {
      return try await perform(request)
    } catch APIError.http(status: 401, problem: _) {
      request.accessToken = try await refreshed(after: used).accessToken
      return try await perform(request)
    }
  }

  // MARK: refresh

  /// `used`로 401을 받은 뒤 쓸 토큰. 다른 요청이 이미 돌렸으면 그 결과를, 진행 중이면 그것을 기다린다
  private func refreshed(after used: SessionTokens) async throws -> SessionTokens {
    guard let current = tokens else { throw SessionError.signedOut }
    if current.refreshToken != used.refreshToken { return current }
    if let refreshing, refreshing.refreshToken == current.refreshToken {
      return try await refreshing.task.value
    }
    // 부른 쪽이 취소돼도 끝까지 가서 회전된 토큰을 저장하도록 구조 밖 Task로 돌린다(MainActor를 이어받는다)
    let task = Task { [self] in try await refresh(current.refreshToken) }
    refreshing = (current.refreshToken, task)
    return try await task.value
  }

  private func refresh(_ refreshToken: String) async throws -> SessionTokens {
    defer {
      if refreshing?.refreshToken == refreshToken { refreshing = nil }
    }
    let pair: TokenPair
    do {
      pair = try await client.send(
        APIRequest(
          method: .post, path: "/v1/auth/refresh", body: RefreshBody(refreshToken: refreshToken)))
    } catch APIError.http(status: 401, problem: _) {
      // 그사이 로그아웃 · 다시 로그인했으면 지금 세션은 건드리지 않는다
      if tokens?.refreshToken == refreshToken { clear() }
      throw SessionError.signedOut
    }
    let renewed = SessionTokens(pair)
    guard tokens?.refreshToken == refreshToken else {
      // 기다리는 동안 로그아웃했다: 새 쌍은 쓰지 않고 서버에서도 무효로 한다
      revoke(renewed.refreshToken)
      throw SessionError.signedOut
    }
    adopt(renewed)
    return renewed
  }

  // MARK: 보관

  /// 새 토큰을 키체인에 쓰고 메모리에도 둔다. 키체인 쓰기가 실패해도 이번 실행 동안은 메모리 토큰으로 이어 간다
  private func adopt(_ new: SessionTokens) {
    keychain.save(new)
    tokens = new
    if userID != new.userID { userID = new.userID }
  }

  private func clear() {
    keychain.delete()
    tokens = nil
    refreshing = nil
    userID = nil
  }

  /// 서버의 refresh token을 무효로 한다(204, 이미 무효여도 204). 결과를 기다리지 않는다
  private func revoke(_ refreshToken: String) {
    Task { [client] in
      try? await client.send(
        APIRequest(
          method: .post, path: "/v1/auth/logout", body: RefreshBody(refreshToken: refreshToken)))
    }
  }
}

nonisolated enum SessionError: Error, Sendable {
  /// 로그인하지 않았거나 refresh가 거절돼 로그아웃 상태가 됐다
  case signedOut
}

/// 로그인 · refresh 성공 응답
private nonisolated struct TokenPair: Decodable, Sendable {
  nonisolated struct User: Decodable, Sendable {
    let id: String
  }

  let accessToken: String
  let refreshToken: String
  let user: User
}

private nonisolated struct NonceResponse: Decodable, Sendable {
  let nonce: String
}

private nonisolated struct RefreshBody: Encodable, Sendable {
  let refreshToken: String
}

extension SessionTokens {
  nonisolated fileprivate init(_ pair: TokenPair) {
    self.init(accessToken: pair.accessToken, refreshToken: pair.refreshToken, userID: pair.user.id)
  }
}
