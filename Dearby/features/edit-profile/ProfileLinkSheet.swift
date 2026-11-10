import SwiftUI

/// 직접 넣는 링크(개인 사이트 · 블로그) 한 개를 더하거나 고치는 시트: 주소 · 이름(선택) · 공개.
/// `original`이 `nil`이면 추가다. 주소에 스킴이 없으면 `https://`를 붙여 보낸다. 같은 주소가 이미 있거나 5개가 넘으면 서버가 400의 `detail`로 알린다
struct ProfileLinkSheet: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  /// 연 때의 링크. 고치기 · 지우기는 보내는 순간 이 주소로 다시 찾는다.
  /// `@State`라 저장으로 프로필이 바뀌어 다시 그려져도 고치기 모드가 유지된다
  @State private var original: ProfileLink?
  @State private var saved: LinkEntry
  @State private var url: String
  @State private var title: String
  @State private var isPublic: Bool
  @State private var isWorking = false
  @State private var errorMessage: String?
  @FocusState private var isFocused: Bool

  init(original: ProfileLink?) {
    _original = State(initialValue: original)
    let start = LinkEntry(
      url: original?.url ?? "", title: original?.title, isPublic: original?.isPublic ?? false)
    _saved = State(initialValue: start)
    _url = State(initialValue: start.url)
    _title = State(initialValue: start.title ?? "")
    _isPublic = State(initialValue: start.isPublic)
  }

  private var isEditing: Bool { original != nil }

  private var current: LinkEntry {
    let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
    return LinkEntry(
      url: url.trimmingCharacters(in: .whitespacesAndNewlines),
      title: cleanTitle.isEmpty ? nil : cleanTitle, isPublic: isPublic)
  }

  private var hasChanges: Bool { current != saved }

  var body: some View {
    EntrySheetFrame(
      title: isEditing ? "링크 수정" : "링크 추가",
      saveTitle: isEditing ? "저장" : "추가",
      hasChanges: hasChanges,
      canSave: !current.url.isEmpty && (hasChanges || !isEditing),
      isBusy: isWorking || profile.isUpdating,
      errorMessage: errorMessage,
      delete: isEditing ? EntryDeletion(title: "링크 지우기") { await save(nil) } : nil,
      onSave: { await save(current) }
    ) {
      Section {
        TextField("example.com", text: $url)
          .focused($isFocused)
          .keyboardType(.URL)
          .textContentType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("주소")
      } header: {
        Text("주소")
      }
      Section {
        TextField("선택", text: $title)
          .accessibilityLabel("이름")
      } header: {
        Text("이름")
      }
      PublicToggleSection(isPublic: $isPublic)
    }
    .onChange(of: url) { _, text in
      let fixed = ProfileInput.line(text, max: ProfileLimits.linkURL)
      if fixed != text { url = fixed }
      errorMessage = nil
    }
    .onChange(of: title) { _, text in
      let fixed = ProfileInput.line(text, max: ProfileLimits.linkTitle)
      if fixed != text { title = fixed }
      errorMessage = nil
    }
    .onAppear { if !isEditing { isFocused = true } }
  }

  /// `link`가 `nil`이면 지운다
  private func save(_ link: LinkEntry?) async {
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
