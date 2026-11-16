import SwiftUI

/// 연락처 · SNS 한 종류를 더하거나 고치는 시트(웹 `EntryForm`과 같은 뜻): 값 + 공개 → 추가 · 저장, 고치기는 맨 아래 지우기.
/// `existing`이 `nil`이면 추가다. 저장은 그 배열만 바로 보내고(화면의 완료와 따로) 성공하면 닫는다.
/// 주소 앞부분이 있는 종류(`linkedin.com/in/` 등)는 프로필 주소를 통째로 붙여 넣으면 사용자 이름만 남긴다.
/// 이메일 · 전화(`isVerifiedOnly`)는 값을 보이기만 하고 공개 여부 바꾸기와 지우기만 한다
struct ProfileEntrySheet: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var model: ProfileEntryModel
  @FocusState private var isFocused: Bool

  private var kind: ProfileEntryKind { model.kind }

  init(kind: ProfileEntryKind, existing: ProfileEntryItem?) {
    _model = State(initialValue: ProfileEntryModel(kind: kind, existing: existing))
  }

  var body: some View {
    EntrySheetFrame(
      title: "\(kind.label) \(model.isEditing ? "수정" : "추가")",
      saveTitle: model.isEditing ? "저장" : "추가",
      hasChanges: model.hasChanges,
      canSave: model.canSave,
      isBusy: model.isWorking || profile.isUpdating,
      errorMessage: model.errorMessage,
      delete: model.isEditing
        ? EntryDeletion(
          title: "\(kind.label) 지우기",
          message: kind.isVerifiedOnly
            ? "지우면 새로 인증해야 다시 넣을 수 있어요" : "프로필에서 빠져요. 다시 넣을 수 있어요"
        ) {
          await model.remove(using: profile) { dismiss() }
        } : nil,
      onSave: { await model.save(using: profile) { dismiss() } }
    ) {
      Section {
        if kind.isVerifiedOnly {
          let shown = kind == .phone ? ProfilePhone.display(model.value) : model.value
          Text(shown).accessibilityLabel("\(kind.label) \(shown)")
        } else {
          HStack(spacing: 0) {
            if let prefix = kind.urlPrefix, kind != .service(.line) {
              Text(prefix)
                .foregroundStyle(Color(.textSecondary))
                .accessibilityHidden(true)
            }
            field
          }
          .dearbyFieldRow()
        }
      } header: {
        Text(kind.label)
      }
      // WhatsApp 값은 전화번호라 공개로 켜면 번호가 그대로 드러난다. 켜기 전에 알린다(서버 profile.md "LINE · WhatsApp 주소")
      PublicToggleSection(
        isPublic: $model.isPublic,
        note: kind == .service(.whatsapp) ? "공개로 켜면 번호가 그대로 보여요" : nil)
    }
    .onChange(of: model.value) { model.fixValue() }
    .onAppear { if !model.isEditing { isFocused = true } }
  }

  private var field: some View {
    TextField(kind.placeholder, text: $model.value)
      .focused($isFocused)
      .keyboardType(keyboard)
      .textInputAutocapitalization(.never)
      .autocorrectionDisabled()
      .accessibilityLabel(kind.label)
  }

  private var keyboard: UIKeyboardType {
    switch kind {
    case .service(.whatsapp): .phonePad
    case .service(.notion): .URL
    default: .default
    }
  }
}
