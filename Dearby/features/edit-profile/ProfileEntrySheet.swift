import SwiftUI

/// 연락처 · SNS 한 종류를 더하거나 고치는 시트(웹 `EntryForm`과 같은 뜻): 값 + 공개 → 추가 · 저장, 고치기는 맨 아래 지우기.
/// `existing`이 `nil`이면 추가다. 저장은 그 배열만 바로 보내고(화면의 완료와 따로) 성공하면 닫는다.
/// 주소 앞부분이 있는 종류(`linkedin.com/in/` 등)는 프로필 주소를 통째로 붙여 넣으면 사용자 이름만 남긴다
struct ProfileEntrySheet: View {
  let kind: ProfileEntryKind
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  /// 연 때의 값(바뀐 것을 가르는 기준). 추가면 빈 값에 비공개다
  @State private var saved: ProfileEntry
  @State private var value: String
  @State private var isPublic: Bool
  @State private var isWorking = false
  @State private var errorMessage: String?
  @FocusState private var isFocused: Bool

  init(kind: ProfileEntryKind, existing: ProfileEntryItem?) {
    self.kind = kind
    let start = ProfileEntry(value: existing?.value ?? "", isPublic: existing?.isPublic ?? false)
    _saved = State(initialValue: start)
    _value = State(initialValue: start.value)
    _isPublic = State(initialValue: start.isPublic)
  }

  private var isEditing: Bool { !saved.value.isEmpty }
  private var trimmed: String { value.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var current: ProfileEntry { ProfileEntry(value: trimmed, isPublic: isPublic) }
  private var hasChanges: Bool { current != saved }

  var body: some View {
    EntrySheetFrame(
      title: "\(kind.label) \(isEditing ? "수정" : "추가")",
      saveTitle: isEditing ? "저장" : "추가",
      hasChanges: hasChanges,
      canSave: !trimmed.isEmpty && (hasChanges || !isEditing),
      isBusy: isWorking || profile.isUpdating,
      errorMessage: errorMessage,
      delete: isEditing ? EntryDeletion(title: "\(kind.label) 지우기") { await save(nil) } : nil,
      onSave: { await save(current) }
    ) {
      Section {
        HStack(spacing: 0) {
          if let prefix = kind.urlPrefix, kind != .service(.line) {
            Text(prefix)
              .foregroundStyle(Color(.textSecondary))
              .accessibilityHidden(true)
          }
          field
        }
      } header: {
        Text(kind.label)
      }
      // WhatsApp 값은 전화번호라 공개로 켜면 번호가 그대로 드러난다. 켜기 전에 알린다(서버 profile.md "LINE · WhatsApp 주소")
      PublicToggleSection(
        isPublic: $isPublic,
        note: kind == .service(.whatsapp) ? "공개로 켜면 번호가 그대로 보여요" : nil)
    }
    .onChange(of: value) { _, text in
      let fixed = ProfileInput.entry(text, for: kind)
      if fixed != text { value = fixed }
      errorMessage = nil
    }
    .onAppear { if !isEditing { isFocused = true } }
  }

  private var field: some View {
    TextField(kind.placeholder, text: $value)
      .focused($isFocused)
      .keyboardType(keyboard)
      .textContentType(contentType)
      .textInputAutocapitalization(.never)
      .autocorrectionDisabled()
      .accessibilityLabel(kind.label)
  }

  private var keyboard: UIKeyboardType {
    switch kind {
    case .email: .emailAddress
    case .phone: .phonePad
    case .service(.whatsapp): .phonePad
    case .service(.notion): .URL
    default: .default
    }
  }

  private var contentType: UITextContentType? {
    switch kind {
    case .email: .emailAddress
    case .phone: .telephoneNumber
    default: nil
    }
  }

  /// `entry`가 `nil`이면 지운다
  private func save(_ entry: ProfileEntry?) async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await profile.update { ProfileEditing.setting(entry, for: kind, in: $0) }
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
