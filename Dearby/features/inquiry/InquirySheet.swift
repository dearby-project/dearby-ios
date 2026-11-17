import SwiftUI

/// 지원팀 문의 시트(서버 inquiry.md, 웹과 같은 뜻): 답장 받을 이메일과 내용을 `POST /v1/inquiries`로 보낸다.
/// 로그인해서 열므로 보낸 사용자가 함께 저장된다. 프로필에 이메일 연락처가 있으면 미리 채운다(서버는 채워 주지 않는다).
/// 입력이 있으면 아래로 쓸어 닫지 못하고 "취소"가 한 번 묻는다. 보내면 닫히고 `onSent`로 알린다
struct InquirySheet: View {
  let onSent: () -> Void
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var model = InquiryModel()
  @State private var isConfirmingClose = false

  var body: some View {
    NavigationStack {
      Form {
        Section("답장 받을 이메일") {
          TextField("이메일", text: emailBinding)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .dearbyFieldRow()
        }
        .dearbyRowSurface()
        Section {
          TextEditor(text: $model.content)
            .dearbyText(.body)
            .frame(minHeight: 160)
            .accessibilityLabel("내용")
            .dearbyFieldRow()
        } header: {
          Text("내용")
        } footer: {
          if let errorMessage = model.errorMessage {
            Text(errorMessage).foregroundStyle(Color(.danger))
          }
        }
        .dearbyRowSurface()
      }
      .dearbyForm()
      .dearbyText(.body)
      .dearbyLeadingTitle("지원팀 문의하기")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button {
            if hasInput { isConfirmingClose = true } else { dismiss() }
          } label: {
            DearbyToolbarLabel("취소")
          }
          .disabled(model.isSending)
        }
        .sharedBackgroundVisibility(.hidden)
      }
      .dearbyBottomCTA("보내기", isEnabled: model.canSend(prefill: prefill)) {
        Task {
          await model.send(prefill: prefill, using: session, dismiss: { dismiss() }, onSent: onSent)
        }
      }
      .confirmationDialog("문의를 보내지 않고 닫을까요?", isPresented: $isConfirmingClose) {
        Button("보내지 않고 닫기", role: .destructive) { dismiss() }
      }
    }
    .interactiveDismissDisabled(model.isSending || hasInput)
    .onChange(of: model.content) { model.fixContent() }
    .onChange(of: model.errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }

  private var prefill: String {
    guard case .loaded(let me) = profile.status else { return "" }
    return me.contacts.first { $0.type == "email" }?.value ?? ""
  }

  private var emailBinding: Binding<String> {
    Binding(
      get: { model.shownEmail(prefill: prefill) },
      set: { model.setEmail($0) })
  }

  private var hasInput: Bool { model.hasInput(prefill: prefill) }
}
