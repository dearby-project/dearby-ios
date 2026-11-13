import Observation
import SwiftUI

/// 현직업 시트(추가 · 고치기)의 초안 · 변경 판정 · 저장과 지우기.
/// 저장은 현직업 배열을 통째로 보내므로 보내는 순간의 최신 프로필에서 (조직, 직무)로 줄을 다시 찾는다.
/// 닫기는 `dismiss`로 받는다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class CurrentJobSheetModel {
  var draft: CurrentJobDraft
  /// 고치는 줄의 키(`CurrentJob.id`). 추가면 `nil`
  let key: String?
  private let original: CurrentJobDraft
  private(set) var isWorking = false
  private(set) var errorMessage: String?

  init(job: CurrentJob?) {
    let start = job.map(CurrentJobDraft.init) ?? CurrentJobDraft()
    draft = start
    original = start
    key = job?.id
  }

  var isEditing: Bool { key != nil }
  var hasChanges: Bool { draft != original }
  /// 조직은 꼭 있어야 한다. 고치기는 바뀐 것이 있어야 누를 수 있다
  var canSave: Bool { draft.organization != nil && (hasChanges || !isEditing) }

  func clearError() {
    errorMessage = nil
  }

  func save(using profile: MyProfileStore, dismiss: () -> Void) async {
    await send(using: profile, dismiss: dismiss) { [draft, key] latest in
      ProfileEditing.settingCurrentJob(draft, replacing: key, in: latest)
    }
  }

  func remove(using profile: MyProfileStore, dismiss: () -> Void) async {
    guard let key else { return }
    await send(using: profile, dismiss: dismiss) { latest in
      ProfileEditing.removingCurrentJob(key, from: latest)
    }
  }

  /// `build`가 `nil`이면 그 줄이 이미 없다(다른 곳에서 바뀜): 다시 불러와 맞추고 닫는다
  private func send(
    using profile: MyProfileStore, dismiss: () -> Void,
    _ build: (MyProfile) -> ProfilePatch?
  ) async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    var isGone = false
    do {
      try await profile.update { latest in
        let patch = build(latest)
        if patch == nil { isGone = true }
        return patch
      }
      if isGone { await profile.load() }
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      if ProfileSaveFailure.isProfileGone(error) {
        await profile.load()
        dismiss()
      } else {
        errorMessage = ProfileSaveFailure.message(for: error)
      }
    }
  }
}
