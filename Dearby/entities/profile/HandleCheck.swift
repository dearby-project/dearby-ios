import SwiftUI

/// 핸들 확인 결과(프로필 만들기와 핸들 바꾸기가 함께 쓴다)
nonisolated enum HandleCheck: Equatable {
  case empty
  case checking
  case available
  case problem(HandleProblem)
  case failed
}

/// 핸들 입력 묶음(시안 ㉗-c2): `@` + 입력 + 쓸 수 있으면 초록 체크, 아래에 형식 안내 한 줄(문제면 빨강).
/// 입력은 소문자 20자로 고치고, 형식을 먼저 보고, 맞으면 입력이 0.3초 멈춘 뒤 서버에 쓸 수 있는지 묻는다.
/// `current`와 같으면 서버에 묻지 않고 쓸 수 있는 것으로 둔다(바꾸기 화면이 버튼을 따로 막는다)
struct HandleFieldSection: View {
  @Environment(MyProfileStore.self) private var profile
  @Binding var handle: String
  @Binding var check: HandleCheck
  var current: String?

  var body: some View {
    Section {
      HStack(spacing: 4) {
        Text("@").foregroundStyle(Color(.textSecondary))
        TextField("핸들", text: $handle)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .keyboardType(.asciiCapable)
        if check == .available {
          Image(systemName: "checkmark.circle.fill")
            .foregroundStyle(.green)
            .accessibilityLabel("쓸 수 있는 핸들이에요")
        }
      }
      .onChange(of: handle) { _, value in
        // 핸들은 대소문자를 가리지 않아 소문자로 바꿔 두고, 20자를 넘게 받지 않는다
        let fixed = String(value.lowercased().prefix(20))
        if fixed != value { handle = fixed }
      }
      .task(id: handle) { await runCheck() }
      .dearbyFieldRow()
    } header: {
      Text("핸들")
    } footer: {
      Text(note)
        .foregroundStyle(noteIsProblem ? Color(.danger) : Color(.textSecondary))
    }
    .dearbyRowSurface()
  }

  private var note: String {
    switch check {
    case .problem(let problem): problem.message
    case .failed: "확인하지 못했어요. 잠시 뒤 다시 입력해 주세요"
    case .empty, .checking, .available: HandleRule.hint
    }
  }

  private var noteIsProblem: Bool {
    switch check {
    case .problem, .failed: true
    case .empty, .checking, .available: false
    }
  }

  private func runCheck() async {
    guard !handle.isEmpty else {
      check = .empty
      return
    }
    guard HandleRule.isValid(handle) else {
      check = .problem(.invalid)
      return
    }
    if handle == current {
      check = .available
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
}
