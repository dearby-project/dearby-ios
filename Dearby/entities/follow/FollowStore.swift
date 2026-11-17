import Foundation
import Observation

/// 조직 · 시리즈 화면 한 곳의 팔로우 상태(`following` · `followerCount`는 `GET /v1/organizations/{id}` · `/v1/programs/{id}`의 응답 끝 두 칸).
/// 누르면 먼저 바꿔 보이고(`following`과 수를 ±1) 서버에 `PUT` · `DELETE`를 보낸다. 실패하면 되돌린다.
/// `PUT`의 응답은 팔로워 수를 돌려줘서 그 값으로 맞춘다(`DELETE`는 본문이 없다). 화면마다 하나씩 만들어 쓴다
@Observable
final class FollowStore {
  let target: FollowTarget
  /// 페이지를 받기 전에는 nil이고 그동안 팔로우 줄을 그리지 않는다
  private(set) var followerCount: Int?
  private(set) var isFollowing = false
  private(set) var isBusy = false

  init(target: FollowTarget) {
    self.target = target
  }

  var isLoaded: Bool { followerCount != nil }

  /// 페이지 응답의 두 칸을 받는다. 누른 요청이 가는 중이면 그 결과가 더 새것이라 건드리지 않는다.
  /// 비로그인이면 `following`이 nil이고 팔로우하지 않은 것으로 그린다
  func adopt(followerCount: Int?, following: Bool?) {
    guard !isBusy else { return }
    self.followerCount = followerCount
    isFollowing = following ?? false
  }

  /// 팔로우하거나 취소한다. 가는 중이면 무시한다. 실패하면 되돌리고 문구를 돌려준다.
  /// 로그인 여부는 부르는 쪽이 먼저 본다
  func toggle(using session: SessionStore) async -> String? {
    guard !isBusy, let before = followerCount else { return nil }
    let wasFollowing = isFollowing
    isFollowing = !wasFollowing
    followerCount = max(0, before + (wasFollowing ? -1 : 1))
    isBusy = true
    defer { isBusy = false }
    #if DEBUG
      if DebugFixtures.isOn { return nil }
    #endif
    do {
      if wasFollowing {
        try await session.send(APIRequest(method: .delete, path: target.path))
      } else {
        let state: FollowState = try await session.send(
          APIRequest(method: .put, path: target.path))
        followerCount = state.followerCount
        isFollowing = state.following
      }
      return nil
    } catch {
      isFollowing = wasFollowing
      followerCount = before
      if case SessionError.signedOut = error { return "로그인이 필요해요" }
      return FollowLabels.failureMessage(for: error, target: target, cancelling: wasFollowing)
    }
  }
}
