import Foundation
import Observation

/// 내 프로젝트 목록(`GET /v1/projects/me`). 내 프로필 탭이 프로필과 따로 불러온다(탭 화면이 `@State`로 가진다)(프로젝트 목록이 실패해도 프로필은 보인다)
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

  /// 다시 묻는다. 묻는 사이 로그아웃하거나 다른 계정이 되면 답을 버린다
  func load(using session: SessionStore) async {
    guard let userID = session.userID else {
      status = .unknown
      return
    }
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
    if session.userID == userID { status = next }
  }
}
