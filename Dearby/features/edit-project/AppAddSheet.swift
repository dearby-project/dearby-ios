import SwiftUI

/// 관련 앱을 링크로 추가하는 시트(시안 ㉙-u8의 링크로 추가): 링크를 넣으면 0.4초 뒤 미리 보기(`GET /v1/related-apps/preview`)로
/// 이름 · 아이콘 · 개발자 · 출시 여부를 보이고 추가한다. 찾지 못한 앱(Google Play · 웹, App Store에서 못 찾음)은 이름을 받는다.
/// `added`는 이미 넣은 앱의 주소(서버가 바꾼 모양)이고 같은 앱이면 넣지 않는다. App Store Connect · Play Console에서 가져오기는 웹에만 있다
struct AppAddSheet: View {
  let onAdd: (RelatedApp) -> Void

  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  @State private var model: AppAddModel
  @FocusState private var isLinkFocused: Bool

  init(added: [String], onAdd: @escaping (RelatedApp) -> Void) {
    self.onAdd = onAdd
    _model = State(initialValue: AppAddModel(added: added))
  }

  var body: some View {
    EntrySheetFrame(
      title: "앱 추가",
      saveTitle: "추가",
      hasChanges: !model.trimmedLink.isEmpty,
      canSave: model.canSave,
      isBusy: false,
      errorMessage: nil,
      onSave: {
        if let loaded = model.loaded { onAdd(loaded.app(typedName: model.trimmedName)) }
        dismiss()
      }
    ) {
      Section {
        TextField("App Store · Google Play · 서비스 주소", text: $model.link)
          .focused($isLinkFocused)
          .keyboardType(.URL)
          .textContentType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("링크")
          .dearbyFieldRow()
      } header: {
        Text("링크")
      }
      if !model.trimmedLink.isEmpty { previewSection }
    }
    .onChange(of: model.link) { model.fixLink() }
    .onChange(of: model.name) { model.fixName() }
    .task(id: PreviewKey(link: model.trimmedLink, retries: model.retries)) {
      await model.loadPreview(using: session)
    }
    .onAppear { isLinkFocused = true }
  }

  @ViewBuilder
  private var previewSection: some View {
    switch model.preview {
    case .idle, .loading:
      Section {
        ProgressView()
          .frame(maxWidth: .infinity)
          .accessibilityLabel("앱 정보를 불러오는 중")
      }
    case .loaded(let found):
      Section {
        RelatedAppLabel(
          app: found.app(
            typedName: model.resolvedName.isEmpty ? shortURL(found) : model.resolvedName))
      } footer: {
        if model.isDuplicate {
          Text("이미 넣은 앱이에요").foregroundStyle(Color(.danger))
        }
      }
      if found.name == nil, !model.isDuplicate {
        Section {
          TextField("앱 이름", text: $model.name)
            .accessibilityLabel("앱 이름")
            .dearbyFieldRow()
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
          Button("다시 시도") { model.retry() }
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
}

private struct PreviewKey: Hashable {
  let link: String
  let retries: Int
}
