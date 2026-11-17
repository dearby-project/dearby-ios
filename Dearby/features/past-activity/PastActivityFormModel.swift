import Observation
import SwiftUI

/// `PastActivityFormSheet`의 입력 · 변경 판정 · 저장과 지우기 흐름(서버 participation.md "등록 요청과 개인 기록").
/// 새 기록은 `POST /v1/past-activity-requests`, 고치기는 `PUT …/{id}`(통째로), 지우기는 `DELETE …/{id}`다.
/// 펼친 기간 휠 · 포커스 · 시트 열림은 화면 상태라 시트가 맡고, 닫기는 시트가 한다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class PastActivityFormModel {
  /// 연 때의 개인 기록(고치기). 저장 · 목록 갱신으로 시트가 다시 그려져도 고치기 모드가 유지된다
  let original: PersonalRecordValue?
  var draft: PastActivityDraft
  private let saved: PastActivityDraft
  private(set) var isWorking = false
  var errorMessage: String?

  init(original: PersonalRecordValue?) {
    self.original = original
    let start = original.map(PastActivityDraft.init) ?? PastActivityDraft()
    draft = start
    saved = start
  }

  var isEditing: Bool { original != nil }
  var hasChanges: Bool { draft != saved }
  var canSave: Bool { draft.isValid() && (hasChanges || !isEditing) }

  // MARK: 입력

  func fixName() {
    let fixed = ProfileInput.line(draft.name, max: PastActivityDraft.maxLine)
    if fixed != draft.name { draft.name = fixed }
    errorMessage = nil
  }

  func fixURL() {
    let fixed = ProfileInput.line(draft.url, max: PastActivityDraft.maxURL)
    if fixed != draft.url { draft.url = fixed }
    errorMessage = nil
  }

  func setInProgress(_ isOn: Bool) {
    draft.to = isOn ? nil : max(draft.from, .current())
    errorMessage = nil
  }

  func clearError() {
    errorMessage = nil
  }

  // MARK: 저장 · 지우기

  /// 저장하면 `dismiss`를 부른다
  func save(using session: SessionStore, dismiss: () -> Void) async {
    guard let body = draft.body else { return }
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    #if DEBUG
      if DebugFixtures.isOn { return dismiss() }
    #endif
    do {
      if let original {
        try await session.send(
          APIRequest(
            method: .put, path: "/v1/past-activity-requests/\(original.id)", body: body))
      } else {
        try await session.send(
          APIRequest(method: .post, path: "/v1/past-activity-requests", body: body))
      }
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      fail(error, dismiss: dismiss)
    }
  }

  func remove(using session: SessionStore, dismiss: () -> Void) async {
    guard let original else { return }
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    #if DEBUG
      if DebugFixtures.isOn { return dismiss() }
    #endif
    do {
      try await session.send(
        APIRequest(method: .delete, path: "/v1/past-activity-requests/\(original.id)"))
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      fail(error, dismiss: dismiss)
    }
  }

  private func fail(_ error: Error, dismiss: () -> Void) {
    if isEditing, PastActivityFailure.isRecordGone(error) {
      // 이미 지워졌거나 활동에 이어졌다: 닫아서 목록이 다시 받아 맞추게 한다
      dismiss()
    } else {
      errorMessage = PastActivityFailure.requestMessage(for: error)
    }
  }
}
