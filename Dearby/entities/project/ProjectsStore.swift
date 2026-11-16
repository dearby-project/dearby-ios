import Foundation
import Observation

/// 내 프로젝트 목록(`GET /v1/projects/me`)과 만들기 · 고치기 · 지우기. 앱 루트가 하나 가지고 내 프로필 탭과 프로필 수정이 함께 쓴다
/// (프로젝트 목록이 실패해도 프로필은 보인다)
@Observable
final class ProjectsStore {
  enum Status: Equatable {
    /// 아직 묻지 않았다(로그아웃 상태 포함)
    case unknown
    case loading
    case loaded([Project])
    case failed
  }

  private(set) var status: Status = .unknown
  /// 만들기 · 고치기 · 지우기가 가는 중(한 번에 하나만 보낸다)
  private(set) var isUpdating = false
  @ObservationIgnored private let session: SessionStore
  /// 목록이 바뀔 때마다 올린다. 묻기(GET)를 시작한 뒤 저장이 끝났으면 늦게 온 옛 답은 버린다
  @ObservationIgnored private var generation = 0

  init(session: SessionStore) {
    self.session = session
  }

  var projects: [Project] {
    if case .loaded(let projects) = status { projects } else { [] }
  }

  /// 다시 묻는다. 묻는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다
  func load() async {
    #if DEBUG
      if DebugFixtures.isOn {
        status = .loaded(DebugFixtures.decode(DebugFixtures.projects, as: ProjectList.self).items)
        return
      }
    #endif
    guard let userID = session.userID else { return reset() }
    let started = generation
    // 이미 보이는 목록은 다시 묻는 동안에도 그대로 둔다
    if case .loaded = status {} else { status = .loading }
    let next: Status
    do {
      let list: ProjectList = try await session.send(
        APIRequest(method: .get, path: "/v1/projects/me"))
      next = .loaded(list.items)
    } catch {
      // 취소는 실패가 아니다. 보이던 목록은 그대로 두고, 불러오는 중이던 표시만 되돌린다
      if error is CancellationError {
        if status == .loading { status = .unknown }
        return
      }
      next = .failed
    }
    if session.userID == userID, generation == started { status = next }
  }

  func reset() {
    generation += 1
    status = .unknown
  }

  /// 프로젝트를 만든다(`id`가 nil, `POST /v1/projects`, 목록 맨 뒤에 붙는다) 또는 폼 통째로 고친다(`PUT /v1/projects/{id}`).
  /// 한 번에 하나만 보내며 이미 가는 중이면 `ProfileUpdateError.busy`. 목록을 아직 못 받았으면 저장 뒤 다시 받는다
  func save(_ draft: ProjectDraft, replacing id: String?) async throws {
    guard !isUpdating else { throw ProfileUpdateError.busy }
    isUpdating = true
    defer { isUpdating = false }
    let userID = session.userID
    let request =
      if let id {
        APIRequest(method: .put, path: "/v1/projects/\(id)", body: draft.body)
      } else {
        APIRequest(method: .post, path: "/v1/projects", body: draft.body)
      }
    let saved: Project = try await session.send(request)
    guard session.userID == userID else { return }
    generation += 1
    guard case .loaded(var items) = status else {
      await load()
      return
    }
    if let index = items.firstIndex(where: { $0.id == saved.id }) {
      items[index] = saved
    } else {
      items.append(saved)
    }
    status = .loaded(items)
  }

  /// 프로젝트를 지운다(`DELETE /v1/projects/{id}`). 이미 없으면(404) 지운 것으로 본다
  func delete(id: String) async throws {
    guard !isUpdating else { throw ProfileUpdateError.busy }
    isUpdating = true
    defer { isUpdating = false }
    let userID = session.userID
    do {
      try await session.send(APIRequest(method: .delete, path: "/v1/projects/\(id)"))
    } catch let error as APIError where error.status == 404 {}
    guard session.userID == userID else { return }
    generation += 1
    if case .loaded(let items) = status {
      status = .loaded(items.filter { $0.id != id })
    } else {
      await load()
    }
  }
}
