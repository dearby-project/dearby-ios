import Observation
import SwiftUI

/// `ProfileEntrySheet`의 입력 · 변경 판정 · 저장과 지우기 흐름.
/// 포커스는 화면 상태라 시트가 맡고, 닫기는 `dismiss`로 받는다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class ProfileEntryModel {
  let kind: ProfileEntryKind
  /// 연 때의 값(바뀐 것을 가르는 기준). 추가면 빈 값에 비공개다
  private let saved: ProfileEntry
  var value: String
  var isPublic: Bool
  private(set) var isWorking = false
  private(set) var errorMessage: String?

  init(kind: ProfileEntryKind, existing: ProfileEntryItem?) {
    self.kind = kind
    let start = ProfileEntry(value: existing?.value ?? "", isPublic: existing?.isPublic ?? false)
    saved = start
    value = start.value
    isPublic = start.isPublic
  }

  var isEditing: Bool { !saved.value.isEmpty }
  private var trimmed: String { value.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var current: ProfileEntry { ProfileEntry(value: trimmed, isPublic: isPublic) }
  var hasChanges: Bool { current != saved }
  var canSave: Bool { !trimmed.isEmpty && (hasChanges || !isEditing) }

  func fixValue() {
    let fixed = ProfileInput.entry(value, for: kind)
    if fixed != value { value = fixed }
    errorMessage = nil
  }

  func save(using profile: MyProfileStore, dismiss: () -> Void) async {
    await send(current, using: profile, dismiss: dismiss)
  }

  func remove(using profile: MyProfileStore, dismiss: () -> Void) async {
    await send(nil, using: profile, dismiss: dismiss)
  }

  /// `entry`가 `nil`이면 지운다
  private func send(_ entry: ProfileEntry?, using profile: MyProfileStore, dismiss: () -> Void)
    async
  {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await profile.update { ProfileEditing.setting(entry, for: kind, in: $0) }
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      if ProfileSaveFailure.isProfileGone(error) || ProfileSaveFailure.isStaleContact(error) {
        await profile.load()
        dismiss()
      } else {
        errorMessage = ProfileSaveFailure.message(for: error)
      }
    }
  }
}
