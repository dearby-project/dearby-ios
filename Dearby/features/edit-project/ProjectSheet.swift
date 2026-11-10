import SwiftUI

/// 프로젝트 만들기 · 고치기 시트(시안 ㉙-u2): 이름 · 작업 기간(시작, 진행 중이 아니면 끝) · 관련 앱 · GitHub 저장소. 최소는 이름과 시작이다.
/// `original`이 nil이면 만든다. 고치기는 폼 통째로 `PUT`하고 맨 아래 지우기 줄이 있다(`DELETE`).
/// * 작업 기간은 행을 누르면 그 자리에서 연 · 월 휠이 펼쳐진다(`YearMonthWheel`). 끝이 시작보다 앞서면 저장할 수 없다
/// * 관련 앱 · 저장소는 시트 위에 시트로 넣고(`AppAddSheet` · `RepositoryAddSheet`), 줄을 밀어 뺀다. 저장해야 서버에 반영된다
/// * 저장소를 넣으면(GitHub 연결 시) 내 기여 수를 센다. 서버가 센 숫자를 기록해 저장할 때 붙이므로 저장 전에 세는 중인 요청을 기다린다
/// * 입력이 있으면 아래로 쓸어 닫지 못하고 취소가 한 번 묻는다(`EntrySheetFrame`)
struct ProjectSheet: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// 연 때의 프로젝트(고치기). 저장 · 목록 갱신으로 시트가 다시 그려져도 고치기 모드가 유지되고 다른 곳에서 지워져도 시트가 비지 않는다
  @State private var original: Project?
  @State private var draft: ProjectDraft
  @State private var saved: ProjectDraft
  @State private var counter: ContributionCounter
  @State private var expanded: PeriodField?
  @State private var adding: Adding?
  @State private var isWorking = false
  @State private var errorMessage: String?
  /// 시트가 닫히는 중(닫히며 세기를 취소해도 안내를 읽지 않는다)
  @State private var isClosing = false
  @FocusState private var isNameFocused: Bool

  enum PeriodField {
    case from, to
  }

  enum Adding: Identifiable {
    case app, repository

    var id: Self { self }
  }

  init(original: Project?, session: SessionStore) {
    _original = State(initialValue: original)
    let start = original.map(ProjectDraft.init) ?? ProjectDraft()
    _draft = State(initialValue: start)
    _saved = State(initialValue: start)
    _counter = State(initialValue: ContributionCounter(session: session))
  }

  private var isEditing: Bool { original != nil }
  private var repositoryNames: [String] { draft.repositories.map(\.fullName) }
  private var hasChanges: Bool { draft != saved || counter.hasNew(in: repositoryNames) }
  private var connected: Bool { profile.status.loadedProfile?.isGitHubConnected == true }

  var body: some View {
    EntrySheetFrame(
      title: isEditing ? "프로젝트 수정" : "프로젝트 추가",
      saveTitle: isEditing ? "저장" : "추가",
      hasChanges: hasChanges,
      canSave: draft.isValid && (hasChanges || !isEditing),
      isBusy: isWorking || projects.isUpdating,
      errorMessage: errorMessage,
      detents: [.large],
      delete: original.map { project in
        EntryDeletion(title: "프로젝트 지우기", message: "지운 프로젝트는 되돌릴 수 없어요") {
          await remove(project)
        }
      },
      onSave: { await save() }
    ) {
      nameSection
      periodSection
      appsSection
      repositoriesSection
    }
    .sheet(item: $adding) { target in
      switch target {
      case .app:
        AppAddSheet(added: draft.relatedApps.map(\.url)) { app in
          draft.relatedApps.append(app)
          errorMessage = nil
        }
      case .repository:
        RepositoryAddSheet(added: repositoryNames) { names in
          addRepositories(names)
        }
      }
    }
    .onChange(of: draft.name) { _, text in
      let fixed = ProfileInput.line(text, max: ProjectLimits.name)
      if fixed != text { draft.name = fixed }
      errorMessage = nil
    }
    .onChange(of: counter.pending.isEmpty) { _, isEmpty in
      guard isEmpty, !isClosing else { return }
      let gotAny = repositoryNames.contains { name in
        counter.isCounted(name) && counter.shown(GitHubRepository(fullName: name)).hasAnyCount
      }
      let message =
        counter.failure.map { ProjectFailure.githubMessage(for: $0, step: .count) }
        ?? (gotAny ? "기여 수를 셌어요" : "기여 수를 얻지 못한 저장소가 있어요")
      AccessibilityNotification.Announcement(message).post()
    }
    .onAppear { if !isEditing { isNameFocused = true } }
    .onDisappear {
      isClosing = true
      counter.cancel()
    }
    // 로그아웃 · 탈퇴로 세션이 끝났다
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
  }

  // MARK: 이름 · 작업 기간

  private var nameSection: some View {
    Section {
      TextField("프로젝트 이름", text: $draft.name)
        .focused($isNameFocused)
        .accessibilityLabel("이름, 필수")
    } header: {
      Text("이름")
    }
  }

  private var periodSection: some View {
    Section {
      periodRow("시작", value: draft.from, field: .from)
      if expanded == .from {
        wheel(selection: $draft.from, label: "시작")
      }
      Toggle("진행 중", isOn: inProgress)
      if let to = draft.to {
        periodRow("끝", value: to, field: .to)
        if expanded == .to {
          wheel(
            selection: Binding(get: { draft.to ?? to }, set: { draft.to = $0 }), label: "끝")
        }
      }
    } header: {
      Text("작업 기간")
    } footer: {
      if draft.isBackwards {
        Text("끝은 시작과 같은 달이거나 그 뒤여야 해요").foregroundStyle(Color(.danger))
      }
    }
  }

  private var inProgress: Binding<Bool> {
    Binding(
      get: { draft.to == nil },
      set: { isOn in
        animate {
          draft.to = isOn ? nil : max(draft.from, .current())
          if expanded == .to { expanded = nil }
        }
        errorMessage = nil
      })
  }

  private func periodRow(_ title: String, value: YearMonth, field: PeriodField) -> some View {
    Button {
      animate { expanded = expanded == field ? nil : field }
    } label: {
      HStack {
        Text(title).foregroundStyle(Color(.textPrimary))
        Spacer()
        Text(value.label)
          .foregroundStyle(expanded == field ? Color.accentColor : Color(.textSecondary))
      }
      .contentShape(.rect)
    }
    .accessibilityLabel(title)
    .accessibilityValue(value.label)
    .accessibilityHint(expanded == field ? "연도와 월 고르기를 접어요" : "연도와 월을 골라요")
  }

  private func wheel(selection: Binding<YearMonth>, label: String) -> some View {
    YearMonthWheel(
      selection: selection, years: 2000...YearMonth.current().year,
      accessibilityLabel: "\(label) 연도와 월"
    )
    .frame(maxWidth: .infinity)
    .listRowInsets(EdgeInsets())
    .onChange(of: selection.wrappedValue) { errorMessage = nil }
  }

  /// 직접 넣는 전환은 0.25초이고 동작 줄이기를 켠 기기에서는 움직이지 않는다
  private func animate(_ change: () -> Void) {
    if reduceMotion {
      change()
    } else {
      withAnimation(.easeInOut(duration: 0.25), change)
    }
  }

  // MARK: 관련 앱 · 저장소

  private var appsSection: some View {
    Section {
      ForEach(draft.relatedApps, id: \.url) { app in
        RelatedAppLabel(app: app, iconSize: 34)
          .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
              draft.relatedApps.removeAll { $0.url == app.url }
            } label: {
              Label("빼기", systemImage: "minus.circle")
            }
          }
      }
      if draft.relatedApps.count < ProjectLimits.items {
        addRow("앱 추가") { adding = .app }
      }
    } header: {
      Text("관련 앱")
    }
  }

  private var repositoriesSection: some View {
    Section {
      ForEach(draft.repositories, id: \.fullName) { repository in
        RepositoryLabel(
          repository: counter.shown(repository),
          isCounting: counter.isCounting(repository.fullName),
          countFailed: counter.isCounted(repository.fullName)
            && !counter.shown(repository).hasAnyCount
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
          Button(role: .destructive) {
            draft.repositories.removeAll { $0.fullName == repository.fullName }
          } label: {
            Label("빼기", systemImage: "minus.circle")
          }
        }
      }
      if draft.repositories.count < ProjectLimits.items {
        addRow("저장소 추가") { adding = .repository }
      }
      if connected, !recountNames.isEmpty, !counterIsBusy {
        Button(counter.failure != nil || anyCounted ? "기여 수 다시 세기" : "기여 수 세기") {
          counter.recount(recountNames)
        }
      }
    } header: {
      Text("GitHub 저장소")
    } footer: {
      if let note = countNote { Text(note) }
    }
  }

  private var counterIsBusy: Bool { !counter.pending.isEmpty }
  private var anyCounted: Bool { repositoryNames.contains { counter.isCounted($0) } }

  /// 얻지 못한 칸이 있는 저장소(다시 세기 대상)
  private var recountNames: [String] {
    draft.repositories.filter { counter.isMissing($0) }.map(\.fullName)
  }

  private var countNote: String? {
    if let failure = counter.failure {
      return ProjectFailure.githubMessage(for: failure, step: .count)
    }
    if repositoryNames.contains(where: { counter.importRequired($0) }) {
      return "세지 못한 저장소가 비공개 · 조직 저장소면 저장소 추가에서 다시 가져온 뒤 세어 주세요. 이름이 바뀌었으면 새 이름으로 넣어 주세요"
    }
    return nil
  }

  private func addRow(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: "plus.circle")
        .foregroundStyle(Color.accentColor)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
  }

  private func addRepositories(_ names: [String]) {
    let fresh = names.filter { !ProjectInput.isRepositoryAdded($0, in: repositoryNames) }
    let room = max(ProjectLimits.items - draft.repositories.count, 0)
    let taken = Array(fresh.prefix(room))
    draft.repositories += taken.map { GitHubRepository(fullName: $0) }
    errorMessage = nil
    if connected { counter.count(taken) }
  }

  // MARK: 저장 · 지우기

  private func save() async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    // 세는 중이면 끝나기를 기다린다: 서버가 센 기록이 있어야 저장할 때 숫자가 붙는다(실패해도 저장한다)
    await counter.settled(upTo: .seconds(8))
    do {
      try await projects.save(draft, replacing: original?.id)
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      await fail(error)
    }
  }

  private func remove(_ project: Project) async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await projects.delete(id: project.id)
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      await fail(error)
    }
  }

  private func fail(_ error: Error) async {
    if isEditing, ProjectFailure.isProjectGone(error) {
      // 이미 지워졌거나 내 것이 아니다: 목록을 다시 받아 맞추고 닫는다
      await projects.load()
      dismiss()
    } else {
      errorMessage = ProjectFailure.saveMessage(for: error)
    }
  }
}
