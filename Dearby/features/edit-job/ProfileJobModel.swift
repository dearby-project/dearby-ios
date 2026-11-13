import Observation
import SwiftUI

/// 직업 화면에서 고를 때마다 바로 저장하는 것들: 지금 상태 · 희망 직무 · 직업 공개.
/// 현직업은 시트가 따로 저장한다(`CurrentJobSheetModel`). 한 번에 하나만 보내고(`MyProfileStore`가 막는다) 실패는 화면의 알림으로 보인다
@Observable
final class ProfileJobModel {
  /// 작업을 시작하는 함수가 Task를 띄우기 전에 켠다(Task가 돌기 전 또 눌리지 않게)
  private(set) var isSaving = false
  var failure: String?

  /// 지금 상태를 바꾼다(`nil` = 선택 안 함, 비운다). 무직은 현직업이 없어야 하므로 `clearingJobs`로 현직업을 함께 지운다
  func chooseStatus(_ status: EmploymentStatus?, clearingJobs: Bool, using store: MyProfileStore) {
    save(using: store) { _ in
      ProfilePatch(employmentStatus: .some(status), currentJobs: clearingJobs ? [] : nil)
    }
  }

  /// 구직 중을 켜고 끈다(지금 상태가 무엇이든 켤 수 있고 현직업은 그대로다)
  func setSeeking(_ isSeeking: Bool, using store: MyProfileStore) {
    save(using: store) { _ in ProfilePatch(jobSeeking: isSeeking) }
  }

  /// 직업(지금 상태 · 현직업 · 희망 직무 · 구직 중) 공개를 바꾼다
  func setPublic(_ isPublic: Bool, using store: MyProfileStore) {
    save(using: store) { _ in ProfilePatch(jobPublic: isPublic) }
  }

  /// 희망 직무를 통째로 바꾼다(고른 순서). 성공하면 `onSaved`
  func saveDesired(
    _ ids: [String], using store: MyProfileStore, onSaved: @escaping () -> Void
  ) {
    save(using: store, onSaved: onSaved) { _ in ProfilePatch(desiredJobIds: ids) }
  }

  private func save(
    using store: MyProfileStore, onSaved: (() -> Void)? = nil,
    _ build: @escaping (MyProfile) -> ProfilePatch?
  ) {
    isSaving = true
    failure = nil
    Task {
      defer { isSaving = false }
      do {
        try await store.update(build)
        onSaved?()
      } catch SessionError.signedOut {
        // 로그아웃으로 화면이 닫힌다
      } catch {
        if ProfileSaveFailure.isProfileGone(error) {
          await store.load()
        } else {
          failure = ProfileSaveFailure.message(for: error)
        }
      }
    }
  }
}
