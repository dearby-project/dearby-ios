import Foundation
import Observation

/// 핸들 사용 가능 확인(`GET /v1/profiles/handle/{handle}`)의 답
nonisolated struct HandleAvailability: Decodable, Sendable {
  let available: Bool
  let reason: HandleProblem?
}

/// 내 프로필 상태. 로그인 직후 프로필이 없으면(404 `PROFILE_NOT_FOUND`) 만들기 화면을 띄우는 판단에 쓴다(서버 profile.md "아직 없을 때")
@Observable
final class MyProfileStore {
  enum Status: Equatable {
    /// 아직 묻지 않았다(로그아웃 상태 포함)
    case unknown
    case loading
    /// 가입만 하고 프로필을 만들지 않았다
    case missing
    case loaded(MyProfile)
    case failed
  }

  private(set) var status: Status = .unknown
  @ObservationIgnored private let session: SessionStore

  init(session: SessionStore) {
    self.session = session
  }

  /// 다시 묻는다. 묻는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다
  func load() async {
    guard let userID = session.userID else { return reset() }
    // 이미 보이는 프로필은 다시 묻는 동안에도 그대로 둔다
    if case .loaded = status {} else { status = .loading }
    let next: Status
    do {
      next = .loaded(try await session.send(APIRequest(method: .get, path: "/v1/profiles/me")))
    } catch let error as APIError where error.code == "PROFILE_NOT_FOUND" {
      next = .missing
    } catch {
      next = error is CancellationError ? .unknown : .failed
    }
    if session.userID == userID { status = next }
  }

  /// 핸들과 이름으로 만든다(`POST /v1/profiles`). 이미 있으면(409 `PROFILE_ALREADY_EXISTS`) 다시 불러온다
  func create(handle: String, name: String) async throws {
    let userID = session.userID
    do {
      let created: MyProfile = try await session.send(
        APIRequest(
          method: .post, path: "/v1/profiles", body: CreateBody(handle: handle, name: name)))
      if session.userID == userID { status = .loaded(created) }
    } catch let error as APIError where error.code == "PROFILE_ALREADY_EXISTS" {
      await load()
    }
  }

  /// 핸들을 바꾼다(`PATCH /v1/profiles/me`). 400 · 409의 `HANDLE_*` 오류는 던진다. 옛 핸들은 바로 풀린다
  func changeHandle(to handle: String) async throws {
    let userID = session.userID
    let updated: MyProfile = try await session.send(
      APIRequest(method: .patch, path: "/v1/profiles/me", body: HandleBody(handle: handle)))
    if session.userID == userID { status = .loaded(updated) }
  }

  /// 핸들을 쓸 수 있는지. 형식은 부르는 쪽이 먼저 본다(`HandleRule`)
  func availability(of handle: String) async throws -> HandleAvailability {
    try await session.send(APIRequest(method: .get, path: "/v1/profiles/handle/\(handle)"))
  }

  func reset() {
    status = .unknown
  }

  private nonisolated struct HandleBody: Encodable, Sendable {
    let handle: String
  }

  private nonisolated struct CreateBody: Encodable, Sendable {
    let handle: String
    let name: String
  }
}
