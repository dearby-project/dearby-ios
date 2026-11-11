import Observation
import SwiftUI

/// `ProjectSheet`의 초안 · 기여 수 세기 · 저장 흐름.
/// 펼친 작업 기간 · 시트 열림 · 포커스는 화면 상태라 시트가 맡고, 닫기는 시트가 한다(저장 · 지우기는 닫아야 하면 true)
@Observable
final class ProjectFormModel {
  /// 연 때의 프로젝트(고치기). 저장 · 목록 갱신으로 시트가 다시 그려져도 고치기 모드가 유지되고 다른 곳에서 지워져도 시트가 비지 않는다
  let original: Project?
  var draft: ProjectDraft
  private let saved: ProjectDraft
  let counter: ContributionCounter
  private(set) var isWorking = false
  var errorMessage: String?
  /// 시트가 닫히는 중(닫히며 세기를 취소해도 안내를 읽지 않는다)
  private var isClosing = false

  init(original: Project?, session: SessionStore) {
    self.original = original
    let start = original.map(ProjectDraft.init) ?? ProjectDraft()
    draft = start
    saved = start
    counter = ContributionCounter(session: session)
  }

  var isEditing: Bool { original != nil }
  var repositoryNames: [String] { draft.repositories.map(\.fullName) }
  var hasChanges: Bool { draft != saved || counter.hasNew(in: repositoryNames) }
  var canSave: Bool { draft.isValid && (hasChanges || !isEditing) }
  var counterIsBusy: Bool { !counter.pending.isEmpty }
  var anyCounted: Bool { repositoryNames.contains { counter.isCounted($0) } }

  /// 얻지 못한 칸이 있는 저장소(다시 세기 대상)
  var recountNames: [String] {
    draft.repositories.filter { counter.isMissing($0) }.map(\.fullName)
  }

  var countNote: String? {
    if let failure = counter.failure {
      return ProjectFailure.githubMessage(for: failure, step: .count)
    }
    if repositoryNames.contains(where: { counter.importRequired($0) }) {
      return "세지 못한 저장소가 비공개 · 조직 저장소면 저장소 추가에서 다시 가져온 뒤 세어 주세요. 이름이 바뀌었으면 새 이름으로 넣어 주세요"
    }
    return nil
  }

  // MARK: 입력

  func fixName() {
    let fixed = ProfileInput.line(draft.name, max: ProjectLimits.name)
    if fixed != draft.name { draft.name = fixed }
    errorMessage = nil
  }

  func setInProgress(_ isOn: Bool) {
    draft.to = isOn ? nil : max(draft.from, .current())
    errorMessage = nil
  }

  func clearError() {
    errorMessage = nil
  }

  func addApp(_ app: RelatedApp) {
    draft.relatedApps.append(app)
    errorMessage = nil
  }

  func removeApp(url: String) {
    draft.relatedApps.removeAll { $0.url == url }
  }

  func removeRepository(fullName: String) {
    draft.repositories.removeAll { $0.fullName == fullName }
  }

  func addRepositories(_ names: [String], connected: Bool) {
    let fresh = names.filter { !ProjectInput.isRepositoryAdded($0, in: repositoryNames) }
    let room = max(ProjectLimits.items - draft.repositories.count, 0)
    let taken = Array(fresh.prefix(room))
    draft.repositories += taken.map { GitHubRepository(fullName: $0) }
    errorMessage = nil
    if connected { counter.count(taken) }
  }

  // MARK: 기여 수 세기

  /// 세기가 끝나면 결과를 읽어 준다
  func announceCountResult() {
    guard counter.pending.isEmpty, !isClosing else { return }
    let gotAny = repositoryNames.contains { name in
      counter.isCounted(name) && counter.shown(GitHubRepository(fullName: name)).hasAnyCount
    }
    let message =
      counter.failure.map { ProjectFailure.githubMessage(for: $0, step: .count) }
      ?? (gotAny ? "기여 수를 셌어요" : "기여 수를 얻지 못한 저장소가 있어요")
    AccessibilityNotification.Announcement(message).post()
  }

  func close() {
    isClosing = true
    counter.cancel()
  }

  // MARK: 저장 · 지우기

  /// 닫아야 할 때 `dismiss`를 부른다(작업 중 표시가 꺼지기 전에 닫아 닫히는 동안 다시 눌리지 않게 한다)
  func save(using projects: ProjectsStore, dismiss: () -> Void) async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    // 세는 중이면 끝나기를 기다린다: 서버가 센 기록이 있어야 저장할 때 숫자가 붙는다(실패해도 저장한다)
    await counter.settled(upTo: .seconds(8))
    do {
      try await projects.save(draft, replacing: original?.id)
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      await fail(error, projects: projects, dismiss: dismiss)
    }
  }

  func remove(_ project: Project, using projects: ProjectsStore, dismiss: () -> Void) async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await projects.delete(id: project.id)
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      await fail(error, projects: projects, dismiss: dismiss)
    }
  }

  private func fail(_ error: Error, projects: ProjectsStore, dismiss: () -> Void) async {
    if isEditing, ProjectFailure.isProjectGone(error) {
      // 이미 지워졌거나 내 것이 아니다: 목록을 다시 받아 맞추고 닫는다
      await projects.load()
      dismiss()
    } else {
      errorMessage = ProjectFailure.saveMessage(for: error)
    }
  }
}
