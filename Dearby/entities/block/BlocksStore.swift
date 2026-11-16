import Foundation
import Observation

/// 내 차단 목록(`GET /v1/blocks/me`)과 차단하기(`PUT /v1/blocks/{handle}`) · 풀기(`DELETE`). 앱에 하나 있고
/// ⋯ 메뉴(공개 프로필 · 받은 명함 · 참가자 목록)가 `차단하기`와 `차단 풀기` 가운데 무엇을 보일지 이 목록으로 정한다.
/// 차단은 상대에게 알리지 않고, 상대가 나를 차단했는지는 알 수 없다(서버가 드러내지 않는다)
@Observable
final class BlocksStore {
  enum Status: Equatable {
    /// 아직 묻지 않았다(로그아웃 상태 포함)
    case idle
    case loading
    case loaded
    case failed(String)
  }

  private(set) var status: Status = .idle
  private(set) var items: [BlockedUser] = []
  /// 차단하기 · 풀기가 가는 중인 핸들
  private(set) var busyHandle: String?
  @ObservationIgnored private var loadedFor: String?

  /// 미리보기 · 가짜 데이터용
  init(items: [BlockedUser]? = nil) {
    if let items {
      self.items = items
      status = .loaded
    }
  }

  func isBlocked(_ handle: String) -> Bool {
    items.contains { $0.handle.caseInsensitiveCompare(handle) == .orderedSame }
  }

  /// 처음 한 번만 묻는다(이 사용자로 이미 받았으면 그대로). 메뉴를 그리는 화면이 부른다
  func loadIfNeeded(using session: SessionStore) async {
    if status == .loaded, loadedFor == session.userID { return }
    await load(using: session)
  }

  /// 다시 받는다. 보이던 목록은 실패해도 그대로 둔다
  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        if status != .loaded {
          items = DebugFixtures.decode(DebugFixtures.blocks, as: BlockedUserList.self).items
        }
        status = .loaded
        loadedFor = session.userID
        return
      }
    #endif
    guard let userID = session.userID else {
      items = []
      status = .idle
      loadedFor = nil
      return
    }
    if loadedFor != userID {
      items = []
      status = .loading
    } else if status != .loaded {
      status = .loading
    }
    do {
      let list: BlockedUserList = try await session.send(
        APIRequest(method: .get, path: "/v1/blocks/me"))
      guard session.userID == userID else { return }
      items = list.items
      loadedFor = userID
      status = .loaded
    } catch is CancellationError {
    } catch SessionError.signedOut {
      items = []
      status = .idle
    } catch {
      if status == .loaded { return }
      status = .failed(LoadFailure.message(for: error, subject: "차단한 사람"))
    }
  }

  /// 차단한다. 이미 차단했어도 성공이다(서버가 처음 시각을 둔다). 실패하면 문구를 돌려준다
  func block(_ target: BlockTarget, using session: SessionStore) async -> String? {
    guard busyHandle == nil else { return nil }
    busyHandle = target.handle
    defer { busyHandle = nil }
    #if DEBUG
      if DebugFixtures.isOn {
        insert(
          BlockedUser(handle: target.handle, name: target.name, imageUrl: nil, blockedAt: .now))
        return nil
      }
    #endif
    do {
      let user: BlockedUser = try await session.send(
        APIRequest(method: .put, path: "/v1/blocks/\(target.handle.lowercased())"))
      insert(user)
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch is CancellationError {
      return nil
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch let error as APIError where error.status == 404 {
      return "찾을 수 없는 프로필이에요. 핸들이 바뀌었거나 탈퇴했어요"
    } catch {
      return "차단하지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  /// 차단을 푼다. 차단하지 않았어도 성공이다. 실패하면 문구를 돌려준다
  func unblock(_ handle: String, using session: SessionStore) async -> String? {
    guard busyHandle == nil else { return nil }
    busyHandle = handle
    defer { busyHandle = nil }
    #if DEBUG
      if DebugFixtures.isOn {
        remove(handle)
        return nil
      }
    #endif
    do {
      try await session.send(
        APIRequest(method: .delete, path: "/v1/blocks/\(handle.lowercased())"))
      remove(handle)
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch is CancellationError {
      return nil
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch let error as APIError where error.status == 404 {
      // 그 사이 탈퇴했다: 목록에서도 빠진다
      remove(handle)
      return nil
    } catch {
      return "차단을 풀지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  /// 로그아웃 · 계정 전환
  func reset() {
    items = []
    status = .idle
    loadedFor = nil
  }

  private func insert(_ user: BlockedUser) {
    items.removeAll { $0.handle.caseInsensitiveCompare(user.handle) == .orderedSame }
    items.insert(user, at: 0)
  }

  private func remove(_ handle: String) {
    items.removeAll { $0.handle.caseInsensitiveCompare(handle) == .orderedSame }
  }
}
