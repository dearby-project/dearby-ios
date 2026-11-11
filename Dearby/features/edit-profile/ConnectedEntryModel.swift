import Observation
import SwiftUI

/// `ConnectedEntrySheet`의 공개 여부 변경 흐름.
/// 닫기는 `dismiss`로 받는다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class ConnectedEntryModel {
  let service: ProfileService
  let name: String
  private let savedPublic: Bool
  var isPublic: Bool
  private(set) var isWorking = false
  private(set) var errorMessage: String?

  init(service: ProfileService, item: ProfileEntryItem) {
    self.service = service
    name = item.value
    savedPublic = item.isPublic
    isPublic = item.isPublic
  }

  var hasChanges: Bool { isPublic != savedPublic }

  func clearError() {
    errorMessage = nil
  }

  func save(using profile: MyProfileStore, dismiss: () -> Void) async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await profile.setPublic(isPublic, of: service)
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      if ProfileSaveFailure.isProfileGone(error) {
        // 연결이 이미 없어졌다: 다시 불러와 줄을 맞추고 닫는다
        await profile.load()
        dismiss()
      } else {
        errorMessage = ProfileSaveFailure.message(for: error)
      }
    }
  }
}
