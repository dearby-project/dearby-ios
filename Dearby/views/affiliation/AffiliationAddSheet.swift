import SwiftUI

/// 소속 추가 시트(계약 02 "소속", 서버 affiliation.md "소속(기관 이메일 인증)"): 조직 검색 → 기관 이메일 → 인증 메일(Firebase 링크) →
/// 링크를 이 기기에서 열면 앱이 받아 바로 잇고, 앱이 열리지 않으면 링크를 붙여 넣는다 → `POST /v1/affiliations`.
/// 앱에 Firebase 설정이 없거나 서버가 꺼 두었으면(503) `지금은 소속 인증을 할 수 없어요`
struct AffiliationAddSheet: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  @State private var model: AffiliationAddModel
  @State private var inbox = AffiliationLinkInbox.shared
  @FocusState private var isFocused: Bool
  let store: AffiliationStore
  /// 끝나고 닫을 때(소속 화면이 토스트를 띄운다)
  var onDone: (Affiliation) -> Void = { _ in }

  /// `organization`이 있으면(다시 인증) 조직 고르기를 건너뛴다
  init(
    userID: String, store: AffiliationStore, organization: OrganizationSummary? = nil,
    onDone: @escaping (Affiliation) -> Void = { _ in }
  ) {
    let model = AffiliationAddModel(userID: userID)
    if let organization, model.step == .organization {
      model.pick(id: organization.id, name: organization.name)
    }
    _model = State(initialValue: model)
    self.store = store
    self.onDone = onDone
  }

  var body: some View {
    NavigationStack {
      Group {
        switch model.step {
        case .organization:
          OrganizationPickerView(
            current: nil, allowsNamed: false, prompt: "학교 · 학과 · 회사 검색"
          ) { picked in
            if case .listed(let id, let name) = picked { model.pick(id: id, name: name) }
          }
        case .email: emailForm
        case .sent: sentForm
        case .done: doneView
        }
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button {
            finish()
          } label: {
            DearbyToolbarLabel(model.step == .done ? "닫기" : "취소")
          }
          .disabled(model.isBusy)
        }
        .sharedBackgroundVisibility(.hidden)
      }
    }
    .interactiveDismissDisabled(model.isBusy)
    // 메일의 링크로 앱이 열리면 받은 코드로 바로 잇는다
    .task { await useInbox() }
    .onAppear { inbox.isSheetOpen = true }
    .onDisappear { inbox.isSheetOpen = false }
    .onChange(of: inbox.code) { Task { await useInbox() } }
    .onChange(of: model.failure) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }

  // MARK: 단계

  private var emailForm: some View {
    Form {
      Group {
        Section {
          TextField("이름@학교.ac.kr", text: $model.email)
            .focused($isFocused)
            .keyboardType(.emailAddress)
            .textContentType(.emailAddress)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.send)
            .onSubmit {
              Task {
                if model.linkCode == nil {
                  await model.send()
                } else {
                  await model.completeWithReceivedLink(store: store, session: session)
                }
              }
            }
            .accessibilityLabel("기관 이메일")
            .dearbyFieldRow()
        } header: {
          Text(model.organizationName.isEmpty ? "기관 이메일" : "\(model.organizationName)의 이메일")
        } footer: {
          if model.linkCode != nil {
            Text("메일의 링크를 받은 주소를 넣어 주세요. 그 주소로 인증을 마쳐요.")
          } else {
            Text("학과는 대학 이메일로 인증해요. 주소는 저장하지 않고 도메인만 남아요. 인증한 소속은 1년 동안 이어져요.")
          }
        }
        if let failure = model.failure {
          Section { Text(failure).dearbyText(.body).foregroundStyle(Color(.danger)) }
        }
        Section {
          Button("조직 다시 고르기") { model.restart() }
        }
      }
      .dearbyRowSurface()
    }
    .dearbyForm()
    .dearbyText(.body)
    .dearbyLeadingTitle("기관 이메일")
    .dearbyBottomCTA(
      model.linkCode == nil ? "인증 메일 받기" : "인증하기",
      isEnabled: model.isEmailValid && !model.isBusy
    ) {
      Task {
        if model.linkCode == nil {
          await model.send()
        } else {
          await model.completeWithReceivedLink(store: store, session: session)
        }
      }
    }
    .onAppear { isFocused = true }
  }

  private var sentForm: some View {
    Form {
      Group {
        Section {
          VStack(alignment: .leading, spacing: 8) {
            Label {
              Text("\(model.trimmedEmail)로 인증 메일을 보냈어요")
                .dearbyText(.innerTitle)
                .foregroundStyle(Color(.textPrimary))
            } icon: {
              Image(systemName: "envelope.badge")
                .foregroundStyle(Color.accentColor)
            }
            Text("이 기기에서 메일의 링크를 누르면 바로 이어져요. 앱이 열리지 않으면 링크를 길게 눌러 복사한 뒤 아래에 붙여 넣어 주세요.")
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
          }
          .padding(.vertical, 4)
        } header: {
          Text(model.organizationName)
        }
        Section {
          HStack(spacing: 8) {
            TextField("메일의 링크", text: $model.linkText)
              .keyboardType(.URL)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .accessibilityLabel("메일의 링크")
            PasteButton(payloadType: String.self) { strings in
              if let text = strings.first { model.linkText = text }
            }
            .buttonBorderShape(.capsule)
            .labelStyle(.titleOnly)
          }
          .dearbyFieldRow()
        } header: {
          Text("링크 붙여 넣기")
        }
        if model.isBusy {
          Section {
            HStack(spacing: 8) {
              ProgressView()
              Text("인증하고 있어요").foregroundStyle(Color(.textSecondary))
            }
          }
        }
        if let failure = model.failure {
          Section { Text(failure).dearbyText(.body).foregroundStyle(Color(.danger)) }
        }
        Section {
          TimelineView(.periodic(from: .now, by: 1)) { context in
            let wait = model.resendWait(now: context.date)
            Button(wait > 0 ? "인증 메일 다시 받기 (\(wait)초)" : "인증 메일 다시 받기") {
              Task { await model.send() }
            }
            .disabled(wait > 0 || model.isBusy)
          }
          Button("다른 주소로 바꾸기") { model.editEmail() }
            .disabled(model.isBusy)
          Button("조직 다시 고르기") { model.restart() }
            .disabled(model.isBusy)
        }
      }
      .dearbyRowSurface()
    }
    .dearbyForm()
    .dearbyText(.body)
    .dearbyLeadingTitle("메일 확인")
    .dearbyBottomCTA(
      "인증하기", isEnabled: !model.linkText.isEmpty && !model.isBusy
    ) {
      Task { await model.completeWithPastedLink(store: store, session: session) }
    }
  }

  private var doneView: some View {
    ContentUnavailableView {
      Label("소속을 인증했어요", systemImage: "checkmark.seal")
    } description: {
      if let verified = model.verified {
        Text(
          "\(verified.organization.name) · \(AffiliationLabels.expiryText(verified))")
      }
    } actions: {
      Button("확인") { finish() }
        .buttonStyle(.dearby())
    }
    .background(Color(.screenBackground))
  }

  // MARK: 동작

  private func useInbox() async {
    guard let code = inbox.code, model.step != .done else { return }
    let organizationID = inbox.organizationID
    inbox.code = nil
    inbox.organizationID = nil
    // 링크의 조직 이름(웹에서 보낸 링크는 조직 id만 싣는다)
    var name: String?
    if let organizationID, organizationID != model.organizationID {
      name = try? await session.sendPublic(
        APIRequest(method: .get, path: "/v1/organizations/\(organizationID)"),
        as: Organization.self
      ).name
    }
    let wasSent = model.step == .sent
    model.receive(code: code, organizationID: organizationID, organizationName: name)
    if wasSent { await model.complete(code: code, store: store, session: session) }
  }

  private func finish() {
    if let verified = model.verified { onDone(verified) }
    dismiss()
  }
}
