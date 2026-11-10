import SwiftUI

/// 지원팀 문의 시트(서버 inquiry.md, 웹과 같은 뜻): 답장 받을 이메일과 내용을 `POST /v1/inquiries`로 보낸다.
/// 로그인해서 열므로 보낸 사용자가 함께 저장된다. 프로필에 이메일 연락처가 있으면 미리 채운다(서버는 채워 주지 않는다).
/// 입력이 있으면 아래로 쓸어 닫지 못하고 "취소"가 한 번 묻는다. 보내면 닫히고 `onSent`로 알린다
struct InquirySheet: View {
  let onSent: () -> Void
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  /// nil이면 이메일 칸을 아직 건드리지 않아 미리 채운 값을 보인다
  @State private var typedEmail: String?
  @State private var content = ""
  @State private var isSending = false
  @State private var errorMessage: String?
  @State private var isConfirmingClose = false

  private static let emailLimit = 254
  private static let contentLimit = 2000

  var body: some View {
    NavigationStack {
      Form {
        Section("답장 받을 이메일") {
          TextField("이메일", text: emailBinding)
            .textContentType(.emailAddress)
            .keyboardType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
        }
        Section {
          TextEditor(text: $content)
            .frame(minHeight: 160)
            .accessibilityLabel("내용")
        } header: {
          Text("내용")
        } footer: {
          if let errorMessage {
            Text(errorMessage).foregroundStyle(Color(.danger))
          }
        }
      }
      .font(.dearby(.body))
      .navigationTitle("지원팀 문의하기")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("취소") {
            if hasInput { isConfirmingClose = true } else { dismiss() }
          }
          .disabled(isSending)
        }
      }
      .dearbyBottomCTA("보내기", isEnabled: canSend) {
        Task { await send() }
      }
      .confirmationDialog("문의를 보내지 않고 닫을까요?", isPresented: $isConfirmingClose) {
        Button("보내지 않고 닫기", role: .destructive) { dismiss() }
      }
    }
    .interactiveDismissDisabled(isSending || hasInput)
    .onChange(of: content) { _, value in
      var fixed = value
      while fixed.unicodeScalars.count > Self.contentLimit { fixed.removeLast() }
      if fixed != value { content = fixed }
      errorMessage = nil
    }
    .onChange(of: errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }

  private var prefill: String {
    guard case .loaded(let me) = profile.status else { return "" }
    return me.contacts.first { $0.type == "email" }?.value ?? ""
  }

  private var email: String {
    (typedEmail ?? prefill).trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var emailBinding: Binding<String> {
    Binding(
      get: { typedEmail ?? prefill },
      set: { value in
        typedEmail = String(value.prefix(Self.emailLimit))
        errorMessage = nil
      })
  }

  private var trimmedContent: String {
    content.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  /// 미리 채운 이메일만 있는 것은 입력으로 치지 않는다
  private var hasInput: Bool {
    !trimmedContent.isEmpty || email != prefill.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private var canSend: Bool {
    !email.isEmpty && !trimmedContent.isEmpty && !isSending
  }

  private func send() async {
    guard email.wholeMatch(of: /[^\s@]+@[^\s@]+\.[^\s@]+/) != nil else {
      errorMessage = "답장 받을 이메일 주소를 확인해 주세요"
      return
    }
    isSending = true
    errorMessage = nil
    defer { isSending = false }
    do {
      try await session.send(
        APIRequest(
          method: .post, path: "/v1/inquiries",
          body: Payload(email: email, content: trimmedContent)))
      dismiss()
      onSent()
    } catch let error as APIError {
      switch (error.status, error.code) {
      case (429, _): errorMessage = "지금은 문의를 받지 못해요. 잠시 뒤 다시 시도해 주세요"
      case (400, _): errorMessage = error.detail ?? Self.failure
      default: errorMessage = Self.failure
      }
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      errorMessage = Self.failure
    }
  }

  private static let failure = "문의를 보내지 못했어요. 다시 시도해 주세요"

  private nonisolated struct Payload: Encodable, Sendable {
    let email: String
    let content: String
  }
}
