import SwiftUI

extension EnvironmentValues {
  /// 프로필 만들기 시트를 연다(시트는 루트에 하나)
  @Entry var openCreateProfile = PresentAction {}
}

/// 처음 프로필 만들기: 핸들과 이름만 받고 나머지는 프로필 수정에서 넣는다(서버 profile.md "만들기").
/// 핸들 입력은 `HandleFieldSection`이 맡는다.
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

  private static let nameLimit = 30

  var body: some View {
    NavigationStack {
      Form {
        HandleFieldSection(handle: $handle, check: $check)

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
          Button("나중에") { dismiss() }.disabled(isCreating)
        }
      }
      .dearbyBottomCTA("만들기", isEnabled: isReady && !isCreating) {
        Task { await create() }
      }
    }
    .interactiveDismissDisabled(isCreating)
    .onChange(of: name) { _, value in
      // 서버는 유니코드 문자(code point) 단위로 30자까지 받는다
      var fixed = value
      while fixed.unicodeScalars.count > Self.nameLimit { fixed.removeLast() }
      if fixed != value { name = fixed }
    }
    .onChange(of: errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
    .task { await prefillName() }
  }

  private var isReady: Bool {
    check == .available && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
      let identities: IdentityList = try? await session.send(
        APIRequest(method: .get, path: "/v1/identities/me")),
      name.isEmpty,
      let displayName = identities.items.lazy.compactMap(\.displayName).first(where: {
        !$0.isEmpty
      })
    else { return }
    name = displayName
  }
}
