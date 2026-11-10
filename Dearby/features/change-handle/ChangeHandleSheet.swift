import SwiftUI

/// 핸들 바꾸기(시안 ㉗-c2): 입력 + 형식 안내 한 줄 + 변경. 바꾸면 바로 저장하고 닫는다.
/// 옛 핸들은 바로 풀리고 옛 웹 주소는 이어지지 않는다(서버 profile.md "핸들 바꾸기")
struct ChangeHandleSheet: View {
  let current: String
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var handle: String
  @State private var check = HandleCheck.empty
  @State private var isSaving = false
  @State private var errorMessage: String?

  init(current: String) {
    self.current = current
    _handle = State(initialValue: current)
  }

  var body: some View {
    NavigationStack {
      Form {
        HandleFieldSection(handle: $handle, check: $check, current: current)
        if let errorMessage {
          Section { Text(errorMessage).foregroundStyle(Color(.danger)) }
        }
      }
      .font(.dearby(.body))
      .navigationTitle("핸들 바꾸기")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("취소") { dismiss() }.disabled(isSaving)
        }
      }
      .dearbyBottomCTA("변경", isEnabled: canSave) {
        Task { await save() }
      }
    }
    .presentationDetents([.medium])
    .interactiveDismissDisabled(isSaving)
    .onChange(of: handle) { errorMessage = nil }
    .onChange(of: errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }

  private var canSave: Bool {
    handle != current && check == .available && !isSaving
  }

  private func save() async {
    isSaving = true
    errorMessage = nil
    defer { isSaving = false }
    do {
      try await profile.changeHandle(to: handle)
      dismiss()
    } catch let error as APIError {
      if let problem = error.code.flatMap(HandleProblem.init(rawValue:)) {
        check = .problem(problem)
      } else {
        errorMessage = error.detail ?? "바꾸지 못했어요. 다시 시도해 주세요"
      }
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      errorMessage = "바꾸지 못했어요. 다시 시도해 주세요"
    }
  }
}
