import Observation
import SwiftUI

/// `ProfileLinkSheet`의 입력 · 변경 판정 · 저장과 지우기 흐름.
/// 포커스는 화면 상태라 시트가 맡고, 닫기는 `dismiss`로 받는다(작업 중 표시가 꺼지기 전에 불러 닫히는 동안 다시 눌리지 않게 한다)
@Observable
final class ProfileLinkModel {
  /// 연 때의 링크. 고치기 · 지우기는 보내는 순간 이 주소로 다시 찾는다.
  /// 저장으로 프로필이 바뀌어 시트가 다시 그려져도 고치기 모드가 유지된다
  let original: ProfileLink?
  private let saved: LinkEntry
  var url: String
  var title: String
  var isPublic: Bool
  private(set) var isWorking = false
  var errorMessage: String?

  init(original: ProfileLink?) {
    self.original = original
    let start = LinkEntry(
      url: original?.url ?? "", title: original?.title, isPublic: original?.isPublic ?? false)
    saved = start
    url = start.url
    title = start.title ?? ""
    isPublic = start.isPublic
  }

  var isEditing: Bool { original != nil }

  private var current: LinkEntry {
    let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
    return LinkEntry(
      url: url.trimmingCharacters(in: .whitespacesAndNewlines),
      title: cleanTitle.isEmpty ? nil : cleanTitle, isPublic: isPublic)
  }

  var hasChanges: Bool { current != saved }
  var canSave: Bool { !current.url.isEmpty && (hasChanges || !isEditing) }

  // MARK: 입력

  func fixURL() {
    let fixed = ProfileInput.line(url, max: ProfileLimits.linkURL)
    if fixed != url { url = fixed }
    errorMessage = nil
  }

  func fixTitle() {
    let fixed = ProfileInput.line(title, max: ProfileLimits.linkTitle)
    if fixed != title { title = fixed }
    errorMessage = nil
  }

  // MARK: 저장

  func save(using profile: MyProfileStore, dismiss: () -> Void) async {
    await send(current, using: profile, dismiss: dismiss)
  }

  func remove(using profile: MyProfileStore, dismiss: () -> Void) async {
    await send(nil, using: profile, dismiss: dismiss)
  }

  /// `link`가 `nil`이면 지운다
  private func send(_ link: LinkEntry?, using profile: MyProfileStore, dismiss: () -> Void) async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await profile.update {
        ProfileEditing.settingLink(link, replacing: original?.url, in: $0)
      }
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
