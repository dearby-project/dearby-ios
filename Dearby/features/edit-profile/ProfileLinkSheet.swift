import SwiftUI

/// 직접 넣는 링크(개인 사이트 · 블로그) 한 개를 더하거나 고치는 시트: 주소 · 이름(선택) · 공개.
/// `original`이 `nil`이면 추가다. 주소에 스킴이 없으면 `https://`를 붙여 보낸다. 같은 주소가 이미 있거나 5개가 넘으면 서버가 400의 `detail`로 알린다
struct ProfileLinkSheet: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var model: ProfileLinkModel
  @FocusState private var isFocused: Bool

  init(original: ProfileLink?) {
    _model = State(initialValue: ProfileLinkModel(original: original))
  }

  var body: some View {
    EntrySheetFrame(
      title: model.isEditing ? "링크 수정" : "링크 추가",
      saveTitle: model.isEditing ? "저장" : "추가",
      hasChanges: model.hasChanges,
      canSave: model.canSave,
      isBusy: model.isWorking || profile.isUpdating,
      errorMessage: model.errorMessage,
      delete: model.isEditing
        ? EntryDeletion(title: "링크 지우기") { await model.remove(using: profile) { dismiss() } }
        : nil,
      onSave: { await model.save(using: profile) { dismiss() } }
    ) {
      Section {
        TextField("example.com", text: $model.url)
          .focused($isFocused)
          .keyboardType(.URL)
          .textContentType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("주소")
          .dearbyFieldRow()
      } header: {
        Text("주소")
      }
      Section {
        TextField("선택", text: $model.title)
          .accessibilityLabel("이름")
          .dearbyFieldRow()
      } header: {
        Text("이름")
      }
      PublicToggleSection(isPublic: $model.isPublic)
    }
    .onChange(of: model.url) { model.fixURL() }
    .onChange(of: model.title) { model.fixTitle() }
    .onAppear { if !model.isEditing { isFocused = true } }
  }
}
