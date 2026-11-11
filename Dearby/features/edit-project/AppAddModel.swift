import Observation
import SwiftUI

/// `AppAddSheet`의 입력 · 미리 보기 불러오기 · 중복 판정.
/// `added`는 이미 넣은 앱의 주소(서버가 바꾼 모양)다. 포커스는 화면 상태라 시트가 맡는다
@Observable
final class AppAddModel {
  enum Preview {
    case idle
    case loading
    case loaded(RelatedAppPreview)
    case failed(Error)
  }

  let added: [String]
  var link = ""
  var name = ""
  private(set) var preview: Preview = .idle
  /// 다시 시도를 누른 횟수(작업 id에 넣어 입력이 바뀔 때와 같이 앞의 요청을 취소하고 새로 건다)
  private(set) var retries = 0

  init(added: [String]) {
    self.added = added
  }

  var trimmedLink: String { link.trimmingCharacters(in: .whitespacesAndNewlines) }
  var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  var loaded: RelatedAppPreview? {
    if case .loaded(let preview) = preview { preview } else { nil }
  }

  var isDuplicate: Bool {
    loaded.map { ProjectInput.isAppAdded($0.url, in: added) } ?? false
  }

  var resolvedName: String { loaded?.name ?? trimmedName }
  var canSave: Bool { loaded != nil && !isDuplicate && !resolvedName.isEmpty }

  func fixLink() {
    let fixed = ProfileInput.line(link, max: ProjectLimits.appURL)
    if fixed != link { link = fixed }
  }

  func fixName() {
    let fixed = ProfileInput.line(name, max: ProjectLimits.appName)
    if fixed != name { name = fixed }
  }

  func retry() {
    retries += 1
  }

  /// 입력이 0.4초 멈추면 묻는다. 입력이 바뀌면 이 작업이 취소돼 앞의 답은 버려진다
  func loadPreview(using session: SessionStore) async {
    guard !trimmedLink.isEmpty else {
      preview = .idle
      return
    }
    let url = trimmedLink
    preview = .loading
    do {
      try await Task.sleep(for: .milliseconds(400))
      let found = try await ProjectLookups.preview(of: url, using: session)
      guard !Task.isCancelled else { return }
      preview = .loaded(found)
    } catch is CancellationError {
      return
    } catch {
      guard !Task.isCancelled else { return }
      preview = .failed(error)
    }
  }
}
