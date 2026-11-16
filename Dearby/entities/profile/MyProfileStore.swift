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

    var isLoaded: Bool {
      if case .loaded = self { true } else { false }
    }

    var loadedProfile: MyProfile? {
      if case .loaded(let profile) = self { profile } else { nil }
    }
  }

  private(set) var status: Status = .unknown
  /// 고치는 요청이 가는 중(화면이 입력을 막는다. 한 번에 하나만 보낸다)
  private(set) var isUpdating = false
  @ObservationIgnored private let session: SessionStore
  /// 프로필이 바뀔 때마다 올린다. 묻기(GET)를 시작한 뒤 고치기가 끝났으면 늦게 온 옛 답은 버린다
  @ObservationIgnored private var generation = 0

  init(session: SessionStore) {
    self.session = session
  }

  /// 다시 묻는다. 묻는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다
  func load() async {
    #if DEBUG
      if DebugFixtures.isOn {
        status = .loaded(DebugFixtures.decode(DebugFixtures.profile))
        return
      }
    #endif
    guard let userID = session.userID else { return reset() }
    let started = generation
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
    if session.userID == userID, generation == started { status = next }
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
    if session.userID == userID {
      generation += 1
      status = .loaded(updated)
    }
  }

  /// 프로필을 고친다(`PATCH /v1/profiles/me`). `build`가 지금의 프로필에서 보낼 본문을 만든다(보내는 순간의 프로필 기준이라
  /// 앞 저장이 반영된 배열에 얹는다). `nil`이면 보낼 것이 없어 그냥 끝난다. 한 번에 하나만 보내며 이미 가는 중이면 `ProfileUpdateError.busy`
  func update(_ build: (MyProfile) -> ProfilePatch?) async throws {
    guard !isUpdating else { throw ProfileUpdateError.busy }
    guard case .loaded(let current) = status else { throw ProfileUpdateError.notLoaded }
    guard let patch = build(current) else { return }
    isUpdating = true
    defer { isUpdating = false }
    let userID = session.userID
    let updated: MyProfile = try await session.send(
      APIRequest(method: .patch, path: "/v1/profiles/me", body: patch))
    if session.userID == userID {
      generation += 1
      status = .loaded(updated)
    }
  }

  /// 연결한 GitHub(`PATCH /v1/social-links/github`) · 디스코드(`PATCH /v1/contacts/discord`)의 공개 여부를 바꾼다.
  /// 응답이 항목 하나뿐이라 프로필은 로컬에서 치환한다. 연결이 없으면 404
  func setPublic(_ isPublic: Bool, of service: ProfileService) async throws {
    let path: String
    switch service {
    case .github: path = "/v1/social-links/github"
    case .discord: path = "/v1/contacts/discord"
    default:
      assertionFailure("공개 여부를 따로 바꾸는 것은 GitHub · 디스코드뿐이다")
      return
    }
    guard !isUpdating else { throw ProfileUpdateError.busy }
    isUpdating = true
    defer { isUpdating = false }
    let userID = session.userID
    try await session.send(
      APIRequest(method: .patch, path: path, body: PublicBody(isPublic: isPublic)))
    if session.userID == userID, case .loaded(let current) = status {
      generation += 1
      status = .loaded(current.settingPublic(isPublic, for: service))
    }
  }

  /// GitHub를 연결한다(`POST /v1/social-links/github`, 서버 profile.md "GitHub 연결"). 인가 code와 verifier · 리디렉션 주소를 서버가 GitHub와 바꾼다.
  /// 새로 연결한 GitHub는 비공개로 시작한다. 성공하면 프로필을 다시 불러와 GitHub 줄과 연결 여부를 맞춘다
  func connectGitHub(code: String, codeVerifier: String, redirectURI: String) async throws {
    guard !isUpdating else { throw ProfileUpdateError.busy }
    isUpdating = true
    let userID = session.userID
    do {
      let _: SocialLink = try await session.send(
        APIRequest(
          method: .post, path: "/v1/social-links/github",
          body: GitHubAuthorizationBody(
            code: code, codeVerifier: codeVerifier, redirectUri: redirectURI)))
    } catch {
      isUpdating = false
      throw error
    }
    isUpdating = false
    guard session.userID == userID else { return }
    generation += 1
    await load()
  }

  /// 핸들을 쓸 수 있는지. 형식은 부르는 쪽이 먼저 본다(`HandleRule`)
  func availability(of handle: String) async throws -> HandleAvailability {
    try await session.send(APIRequest(method: .get, path: "/v1/profiles/handle/\(handle)"))
  }

  func reset() {
    status = .unknown
  }

  private nonisolated struct PublicBody: Encodable, Sendable {
    let isPublic: Bool

    private enum CodingKeys: String, CodingKey {
      case isPublic = "public"
    }
  }

  private nonisolated struct HandleBody: Encodable, Sendable {
    let handle: String
  }

  private nonisolated struct CreateBody: Encodable, Sendable {
    let handle: String
    let name: String
  }
}

nonisolated enum ProfileUpdateError: Error, Sendable {
  /// 앞의 저장이 아직 가는 중이다
  case busy
  /// 프로필을 아직 불러오지 못했다
  case notLoaded
}
