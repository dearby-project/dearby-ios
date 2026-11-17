import Foundation
import Observation

/// 내가 팔로우한 곳(`GET /v1/follows/me`): 조직과 시리즈 두 묶음. 설정 › 팔로우한 곳이 쓴다.
/// 취소는 먼저 줄을 빼고 `DELETE`를 보내며, 실패하면 있던 자리로 되돌린다
@Observable
final class MyFollowsStore {
  enum Status: Equatable {
    case idle
    case loading
    case loaded
    case failed(String)
  }

  private(set) var status: Status = .idle
  private(set) var organizations: [FollowedOrganization] = []
  private(set) var programs: [FollowedProgram] = []

  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        if status != .loaded {
          let follows = DebugFixtures.decode(DebugFixtures.myFollows, as: MyFollows.self)
          organizations = follows.organizations
          programs = follows.programs
        }
        status = .loaded
        return
      }
    #endif
    if status != .loaded { status = .loading }
    do {
      let follows: MyFollows = try await session.send(
        APIRequest(method: .get, path: "/v1/follows/me"))
      organizations = follows.organizations
      programs = follows.programs
      status = .loaded
    } catch is CancellationError {
    } catch {
      // 보이던 목록은 실패해도 그대로 둔다
      if status != .loaded {
        status = .failed(LoadFailure.message(for: error, subject: "팔로우한 곳"))
      }
    }
  }

  /// 조직 팔로우를 취소한다. 실패하면 되돌리고 문구를 돌려준다
  func unfollow(_ item: FollowedOrganization, using session: SessionStore) async -> String? {
    guard let index = organizations.firstIndex(of: item) else { return nil }
    organizations.remove(at: index)
    let failure = await cancel(.organization(item.id), using: session)
    if failure != nil, !organizations.contains(item) {
      organizations.insert(item, at: min(index, organizations.count))
    }
    return failure
  }

  /// 시리즈 팔로우를 취소한다. 실패하면 되돌리고 문구를 돌려준다
  func unfollow(_ item: FollowedProgram, using session: SessionStore) async -> String? {
    guard let index = programs.firstIndex(of: item) else { return nil }
    programs.remove(at: index)
    let failure = await cancel(.program(item.id), using: session)
    if failure != nil, !programs.contains(item) {
      programs.insert(item, at: min(index, programs.count))
    }
    return failure
  }

  private func cancel(_ target: FollowTarget, using session: SessionStore) async -> String? {
    #if DEBUG
      if DebugFixtures.isOn { return nil }
    #endif
    do {
      try await session.send(APIRequest(method: .delete, path: target.path))
      return nil
    } catch {
      if case SessionError.signedOut = error { return nil }
      return FollowLabels.failureMessage(for: error, target: target, cancelling: true)
    }
  }
}
