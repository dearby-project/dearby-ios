import Observation
import SwiftUI

/// `ChangeHandleSheet`의 입력 · 확인 결과 · 변경 흐름.
/// 닫기는 `dismiss`로 받는다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class ChangeHandleModel {
  let current: String
  var handle: String
  var check = HandleCheck.empty
  private(set) var isSaving = false
  var errorMessage: String?

  init(current: String) {
    self.current = current
    handle = current
  }

  var canSave: Bool { handle != current && check == .available && !isSaving }

  func save(using profile: MyProfileStore, dismiss: () -> Void) async {
    isSaving = true
    errorMessage = nil
    defer { isSaving = false }
    do {
      try await profile.changeHandle(to: handle)
      dismiss()
    } catch let error as APIError {
      if let problem = error.code.flatMap(HandleProblem.init(rawValue:)) {
        check = .problem(problem)
      } else {
        errorMessage = error.detail ?? "바꾸지 못했어요. 다시 시도해 주세요"
      }
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      errorMessage = "바꾸지 못했어요. 다시 시도해 주세요"
    }
  }
}
