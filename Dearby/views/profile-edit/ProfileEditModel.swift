import Observation
import SwiftUI

/// 이름 · 직업 · 소개와 공개 둘의 초안
struct ProfileEditDraft: Equatable {
  var name: String
  var job: String
  var jobPublic: Bool
  var bio: String
  var bioPublic: Bool

  init(_ profile: MyProfile) {
    name = profile.name
    job = profile.job ?? ""
    jobPublic = profile.jobPublic
    bio = profile.bio ?? ""
    bioPublic = profile.bioPublic
  }

  /// 앞뒤 공백을 지우고 값이 없는 직업 · 소개의 공개는 끈다(서버 규칙과 같다). 바뀐 것을 가를 때와 보낼 때 쓴다
  var normalized: ProfileEditDraft {
    var copy = self
    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.job = job.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.bio = bio.trimmingCharacters(in: .whitespacesAndNewlines)
    if copy.job.isEmpty { copy.jobPublic = false }
    if copy.bio.isEmpty { copy.bioPublic = false }
    return copy
  }
}

/// `ProfileEditForm`의 초안 · 저장 · 줄 지우기 · 프로젝트 지우기 흐름.
/// 시트 · 취소 확인 · 지울 프로젝트 확인은 화면 상태라 화면이 맡고, 닫기는 `dismiss`로 받는다
@Observable
final class ProfileEditModel {
  var draft: ProfileEditDraft
  private let baseline: ProfileEditDraft
  /// 작업을 시작하는 함수가 Task를 띄우기 전에 켠다(Task가 돌기 전 또 눌리지 않게)
  private(set) var isSaving = false
  var failure: String?

  init(profile: MyProfile) {
    let start = ProfileEditDraft(profile).normalized
    draft = start
    baseline = start
  }

  var isDirty: Bool { draft.normalized != baseline }
  var hasName: Bool { !draft.normalized.name.isEmpty }

  func isEmpty(_ key: KeyPath<ProfileEditDraft, String>) -> Bool {
    draft[keyPath: key].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  // MARK: 입력

  func fixName() {
    let fixed = ProfileInput.line(draft.name, max: ProfileLimits.name)
    if fixed != draft.name { draft.name = fixed }
  }

  func fixJob() {
    let fixed = ProfileInput.line(draft.job, max: ProfileLimits.job)
    if fixed != draft.job { draft.job = fixed }
    // 값을 비우면 공개는 꺼진다(서버 규칙). 다시 넣으면 꺼진 채 시작한다
    if isEmpty(\.job) { draft.jobPublic = false }
  }

  func fixBio() {
    let fixed = ProfileInput.bio(draft.bio)
    if fixed != draft.bio { draft.bio = fixed }
    if isEmpty(\.bio) { draft.bioPublic = false }
  }

  // MARK: 저장

  func save(using store: MyProfileStore, dismiss: @escaping () -> Void) {
    isSaving = true
    Task {
      defer { isSaving = false }
      guard isDirty else { return dismiss() }
      let next = draft.normalized
      do {
        try await store.update { _ in
          ProfilePatch(
            name: next.name, job: next.job, jobPublic: next.jobPublic, bio: next.bio,
            bioPublic: next.bioPublic)
        }
        dismiss()
      } catch SessionError.signedOut {
        dismiss()
      } catch {
        fail(error, store: store, dismiss: dismiss)
      }
    }
  }

  /// 줄을 밀어서 지운다. 밀어 나온 빨간 버튼을 누르는 것이 확인이다
  func delete(
    _ change: ProfileEntryDeletion, using store: MyProfileStore, dismiss: @escaping () -> Void
  ) {
    isSaving = true
    Task {
      defer { isSaving = false }
      do {
        try await store.update { latest in
          switch change {
          case .entry(let kind): ProfileEditing.setting(nil, for: kind, in: latest)
          case .link(let url): ProfileEditing.settingLink(nil, replacing: url, in: latest)
          }
        }
      } catch SessionError.signedOut {
        dismiss()
      } catch {
        fail(error, store: store, dismiss: dismiss)
      }
    }
  }

  /// 프로젝트를 지운다. 이미 없으면(404) 지운 것으로 보고, 내 것이 아니면(403) 목록을 다시 받아 맞춘다
  func deleteProject(
    _ project: Project, using projects: ProjectsStore, dismiss: @escaping () -> Void
  ) {
    isSaving = true
    Task {
      defer { isSaving = false }
      do {
        try await projects.delete(id: project.id)
      } catch SessionError.signedOut {
        dismiss()
      } catch {
        if ProjectFailure.isProjectGone(error) {
          await projects.load()
        } else {
          failure = ProjectFailure.saveMessage(for: error)
        }
      }
    }
  }

  private func fail(_ error: Error, store: MyProfileStore, dismiss: @escaping () -> Void) {
    if ProfileSaveFailure.isProfileGone(error) {
      Task {
        await store.load()
        dismiss()
      }
    } else if ProfileSaveFailure.isStaleContact(error) {
      // 입력 중인 이름 · 직업 · 소개 초안이 있는 화면이라 닫지 않고 다시 불러와 줄만 맞춘다
      Task { await store.load() }
    } else {
      failure = ProfileSaveFailure.message(for: error)
    }
  }
}
