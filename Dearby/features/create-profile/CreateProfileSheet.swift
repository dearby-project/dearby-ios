import SwiftUI

extension EnvironmentValues {
  /// 프로필 만들기 시트를 연다(시트는 루트에 하나)
  @Entry var openCreateProfile = PresentAction {}
}

/// 처음 프로필 만들기: 핸들과 이름만 받고 나머지는 프로필 수정에서 넣는다(서버 profile.md "만들기").
/// 핸들은 입력하는 동안 형식을 먼저 보고, 맞으면 입력이 0.3초 멈춘 뒤 서버에 쓸 수 있는지 묻는다.
/// "나중에"나 아래로 쓸기로 닫는다. 만들면 닫힌다.
struct CreateProfileSheet: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var handle = ""
  @State private var name = ""
  @State private var check = HandleCheck.empty
  @State private var isCreating = false
  @State private var errorMessage: String?

  /// 핸들 확인 결과
  enum HandleCheck: Equatable {
    case empty
    case checking
    case available
    case problem(HandleProblem)
    case failed
  }

  private static let nameLimit = 30

  var body: some View {
    NavigationStack {
      Form {
        Section {
          HStack(spacing: 4) {
            Text("@").foregroundStyle(Color(.textSecondary))
            TextField("핸들", text: $handle)
              .textContentType(.username)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .keyboardType(.asciiCapable)
            if check == .available {
              Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .accessibilityLabel("쓸 수 있는 핸들이에요")
            }
          }
        } header: {
          Text("핸들")
        } footer: {
          Text(handleNote)
            .foregroundStyle(handleNoteIsProblem ? Color(.danger) : Color(.textSecondary))
        }

        Section {
          TextField("이름", text: $name)
            .textContentType(.name)
        } header: {
          Text("이름 *")
        } footer: {
          if let errorMessage {
            Text(errorMessage).foregroundStyle(Color(.danger))
          }
        }
      }
      .font(.dearby(.body))
      .navigationTitle("프로필 만들기")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("나중에") { dismiss() }
        }
      }
      .safeAreaInset(edge: .bottom) {
        Button {
          Task { await create() }
        } label: {
          Text("만들기")
            .font(.dearby(.headline))
            .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(Color(.tealFill))
        .disabled(!isReady || isCreating)
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 8)
      }
    }
    .interactiveDismissDisabled(isCreating)
    .onChange(of: handle) { _, value in
      // 핸들은 대소문자를 가리지 않아 소문자로 바꿔 두고, 20자를 넘게 받지 않는다
      let fixed = String(value.lowercased().prefix(20))
      if fixed != value { handle = fixed }
    }
    .onChange(of: name) { _, value in
      // 서버는 유니코드 문자(code point) 단위로 30자까지 받는다
      var fixed = value
      while fixed.unicodeScalars.count > Self.nameLimit { fixed.removeLast() }
      if fixed != value { name = fixed }
    }
    .onChange(of: errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
    .task(id: handle) { await checkHandle() }
    .task { await prefillName() }
  }

  private var isReady: Bool {
    check == .available && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  private var handleNote: String {
    switch check {
    case .problem(let problem): problem.message
    case .failed: "확인하지 못했어요. 잠시 뒤 다시 입력해 주세요"
    case .empty, .checking, .available: HandleRule.hint
    }
  }

  private var handleNoteIsProblem: Bool {
    switch check {
    case .problem, .failed: true
    case .empty, .checking, .available: false
    }
  }

  private func checkHandle() async {
    guard !handle.isEmpty else {
      check = .empty
      return
    }
    guard HandleRule.isValid(handle) else {
      check = .problem(.invalid)
      return
    }
    check = .checking
    try? await Task.sleep(for: .milliseconds(300))
    guard !Task.isCancelled else { return }
    do {
      let answer = try await profile.availability(of: handle)
      guard !Task.isCancelled else { return }
      if answer.available {
        check = .available
      } else {
        check = answer.reason.map { .problem($0) } ?? .failed
      }
    } catch is CancellationError {
    } catch {
      if !Task.isCancelled { check = .failed }
    }
  }

  private func create() async {
    isCreating = true
    errorMessage = nil
    defer { isCreating = false }
    do {
      try await profile.create(
        handle: handle, name: name.trimmingCharacters(in: .whitespacesAndNewlines))
      dismiss()
    } catch let error as APIError {
      if let problem = error.code.flatMap(HandleProblem.init(rawValue:)) {
        check = .problem(problem)
      } else {
        errorMessage = error.detail ?? "만들지 못했어요. 다시 시도해 주세요"
      }
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      errorMessage = "만들지 못했어요. 다시 시도해 주세요"
    }
  }

  /// 연결된 로그인의 이름으로 이름 칸을 미리 채운다(서버 profile.md "만들기"). 못 받으면 비워 둔다
  private func prefillName() async {
    guard
      let identities: Identities = try? await session.send(
        APIRequest(method: .get, path: "/v1/identities/me")),
      name.isEmpty,
      let displayName = identities.items.lazy.compactMap(\.displayName).first(where: {
        !$0.isEmpty
      })
    else { return }
    name = displayName
  }

  private nonisolated struct Identities: Decodable, Sendable {
    nonisolated struct Item: Decodable, Sendable {
      let displayName: String?
    }

    let items: [Item]
  }
}
