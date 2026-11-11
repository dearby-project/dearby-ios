import Observation
import SwiftUI

/// `CreateProfileSheet`의 입력 · 이름 미리 채우기 · 만들기 흐름.
/// 닫기는 `dismiss`로 받는다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class CreateProfileModel {
  private static let nameLimit = 30

  var handle = ""
  var name = ""
  var check = HandleCheck.empty
  private(set) var isCreating = false
  var errorMessage: String?

  var isReady: Bool {
    check == .available && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  var canCreate: Bool { isReady && !isCreating }

  func fixName() {
    // 서버는 유니코드 문자(code point) 단위로 30자까지 받는다
    var fixed = name
    while fixed.unicodeScalars.count > Self.nameLimit { fixed.removeLast() }
    if fixed != name { name = fixed }
  }

  func create(using profile: MyProfileStore, dismiss: () -> Void) async {
    isCreating = true
    errorMessage = nil
    defer { isCreating = false }
    do {
      try await profile.create(
        handle: handle, name: name.trimmingCharacters(in: .whitespacesAndNewlines))
      dismiss()
    } catch let error as APIError {
      if let problem = error.code.flatMap(HandleProblem.init(rawValue:)) {
        check = .problem(problem)
      } else {
        errorMessage = error.detail ?? "만들지 못했어요. 다시 시도해 주세요"
      }
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      errorMessage = "만들지 못했어요. 다시 시도해 주세요"
    }
  }

  /// 연결된 로그인의 이름으로 이름 칸을 미리 채운다(서버 profile.md "만들기"). 못 받으면 비워 둔다
  func prefillName(using session: SessionStore) async {
    guard
      let identities: IdentityList = try? await session.send(
        APIRequest(method: .get, path: "/v1/identities/me")),
      name.isEmpty,
      let displayName = identities.items.lazy.compactMap(\.displayName).first(where: {
        !$0.isEmpty
      })
    else { return }
    name = displayName
  }
}
