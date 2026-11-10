import SwiftUI

/// 관련 앱을 링크로 추가하는 시트(시안 ㉙-u8의 링크로 추가): 링크를 넣으면 0.4초 뒤 미리 보기(`GET /v1/related-apps/preview`)로
/// 이름 · 아이콘 · 개발자 · 출시 여부를 보이고 추가한다. 찾지 못한 앱(Google Play · 웹, App Store에서 못 찾음)은 이름을 받는다.
/// `added`는 이미 넣은 앱의 주소(서버가 바꾼 모양)이고 같은 앱이면 넣지 않는다. App Store Connect · Play Console에서 가져오기는 웹에만 있다
struct AppAddSheet: View {
  let added: [String]
  let onAdd: (RelatedApp) -> Void

  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  @State private var link = ""
  @State private var name = ""
  @State private var preview: Preview = .idle
  /// 다시 시도를 누른 횟수(작업 id에 넣어 입력이 바뀔 때와 같이 앞의 요청을 취소하고 새로 건다)
  @State private var retries = 0
  @FocusState private var isLinkFocused: Bool

  enum Preview {
    case idle
    case loading
    case loaded(RelatedAppPreview)
    case failed(Error)
  }

  private var trimmedLink: String { link.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  private var loaded: RelatedAppPreview? {
    if case .loaded(let preview) = preview { preview } else { nil }
  }

  private var isDuplicate: Bool {
    loaded.map { ProjectInput.isAppAdded($0.url, in: added) } ?? false
  }

  private var resolvedName: String { loaded?.name ?? trimmedName }

  var body: some View {
    EntrySheetFrame(
      title: "앱 추가",
      saveTitle: "추가",
      hasChanges: !trimmedLink.isEmpty,
      canSave: loaded != nil && !isDuplicate && !resolvedName.isEmpty,
      isBusy: false,
      errorMessage: nil,
      onSave: {
        if let loaded { onAdd(loaded.app(typedName: trimmedName)) }
        dismiss()
      }
    ) {
      Section {
        TextField("App Store · Google Play · 서비스 주소", text: $link)
          .focused($isLinkFocused)
          .keyboardType(.URL)
          .textContentType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("링크")
      } header: {
        Text("링크")
      }
      if !trimmedLink.isEmpty { previewSection }
    }
    .onChange(of: link) { _, text in
      let fixed = ProfileInput.line(text, max: ProjectLimits.appURL)
      if fixed != text { link = fixed }
    }
    .onChange(of: name) { _, text in
      let fixed = ProfileInput.line(text, max: ProjectLimits.appName)
      if fixed != text { name = fixed }
    }
    .task(id: PreviewKey(link: trimmedLink, retries: retries)) { await loadPreview() }
    .onAppear { isLinkFocused = true }
  }

  @ViewBuilder
  private var previewSection: some View {
    switch preview {
    case .idle, .loading:
      Section {
        ProgressView()
          .frame(maxWidth: .infinity)
          .accessibilityLabel("앱 정보를 불러오는 중")
      }
    case .loaded(let found):
      Section {
        RelatedAppLabel(
          app: found.app(typedName: resolvedName.isEmpty ? shortURL(found) : resolvedName))
      } footer: {
        if isDuplicate {
          Text("이미 넣은 앱이에요").foregroundStyle(Color(.danger))
        }
      }
      if found.name == nil, !isDuplicate {
        Section {
          TextField("앱 이름", text: $name)
            .accessibilityLabel("앱 이름")
        } header: {
          Text("앱 이름")
        } footer: {
          Text(nameNote(found))
        }
      }
    case .failed(let error):
      Section {
        Text(ProjectFailure.previewMessage(for: error)).foregroundStyle(Color(.danger))
        if ProjectFailure.canRetryPreview(error) {
          Button("다시 시도") { retries += 1 }
        }
      }
    }
  }

  private func shortURL(_ found: RelatedAppPreview) -> String {
    found.url.replacing(/(?i)^https?:\/\//, with: "")
  }

  private func nameNote(_ found: RelatedAppPreview) -> String {
    switch found.appLinkType {
    case "APP_STORE": "App Store에서 찾지 못했어요. 출시 전이거나 다른 나라 앱이면 이름을 넣어 주세요"
    case "GOOGLE_PLAY": "Google Play 앱은 이름을 넣어 주세요"
    default: "서비스는 이름을 넣어 주세요"
    }
  }

  /// 입력이 0.4초 멈추면 묻는다. 입력이 바뀌면 이 작업이 취소돼 앞의 답은 버려진다
  private func loadPreview() async {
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

private struct PreviewKey: Hashable {
  let link: String
  let retries: Int
}
