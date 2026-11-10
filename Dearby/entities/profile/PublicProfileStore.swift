import Foundation
import Observation

/// 다른 사람의 교환 전 프로필 하나(`GET /v1/profiles/{handle}`, 토큰 없이). 화면마다 하나씩 만들어 쓴다.
/// 로그인 여부와 상관없고 세션이 바뀌어도 답은 같다(공개 항목만 온다)
@Observable
final class PublicProfileStore {
  enum Status: Equatable {
    case loading
    case loaded(PublicProfile)
    /// 그 핸들의 프로필이 없다(404 `PROFILE_NOT_FOUND`, 탈퇴한 사용자와 바꾸기 전의 옛 핸들 포함). 핸들 형식이 틀려도 같다
    case notFound
    case failed
  }

  let handle: String
  private(set) var status: Status = .loading

  /// `handle`은 앞의 `@` 없이, 대소문자는 가리지 않는다(서버가 소문자로 본다)
  init(handle: String) {
    self.handle = handle.lowercased()
  }

  /// 다시 묻는다. 세션은 공개 경로를 토큰 없이 부르는 길(`sendPublic`)에만 쓴다
  func load(using session: SessionStore) async {
    // 형식이 틀린 핸들은 서버에 닿지 않는다(경로에 쓸 수 없는 글자가 들 수 있다)
    guard HandleRule.isValid(handle) else {
      status = .notFound
      return
    }
    // 이미 보이는 프로필은 다시 묻는 동안에도 그대로 둔다
    if case .loaded = status {} else { status = .loading }
    do {
      let profile: PublicProfile = try await session.sendPublic(
        APIRequest(method: .get, path: "/v1/profiles/\(handle)"))
      status = .loaded(profile)
    } catch let error as APIError where error.status == 404 {
      status = .notFound
    } catch is CancellationError {
      // 화면이 사라지며 취소됐다. 상태는 그대로 두고 다시 나타나면 다시 묻는다
    } catch {
      // 보이던 프로필이 있으면 그대로 둔다
      if case .loaded = status { return }
      status = .failed
    }
  }
}
