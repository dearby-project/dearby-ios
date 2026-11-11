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

  @State private var model: ProjectFormModel
  @State private var expanded: PeriodField?
  @State private var adding: Adding?
  @FocusState private var isNameFocused: Bool

  enum PeriodField {
    case from, to
  }

  enum Adding: Identifiable {
    case app, repository

    var id: Self { self }
  }

  init(original: Project?, session: SessionStore) {
    _model = State(initialValue: ProjectFormModel(original: original, session: session))
  }

  private var connected: Bool { profile.status.loadedProfile?.isGitHubConnected == true }

  var body: some View {
    EntrySheetFrame(
      title: model.isEditing ? "프로젝트 수정" : "프로젝트 추가",
      saveTitle: model.isEditing ? "저장" : "추가",
      hasChanges: model.hasChanges,
      canSave: model.draft.isValid && (model.hasChanges || !model.isEditing),
      isBusy: model.isWorking || projects.isUpdating,
      errorMessage: model.errorMessage,
      detents: [.large],
      delete: model.original.map { project in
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
        AppAddSheet(added: model.draft.relatedApps.map(\.url)) { app in
          model.addApp(app)
        }
      case .repository:
        RepositoryAddSheet(added: model.repositoryNames) { names in
          model.addRepositories(names, connected: connected)
        }
      }
    }
    .onChange(of: model.draft.name) { model.fixName() }
    .onChange(of: model.counter.pending.isEmpty) { model.announceCountResult() }
    .onAppear { if !model.isEditing { isNameFocused = true } }
    .onDisappear { model.close() }
    // 로그아웃 · 탈퇴로 세션이 끝났다
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
  }

  // MARK: 이름 · 작업 기간

  private var nameSection: some View {
    Section {
      TextField("프로젝트 이름", text: $model.draft.name)
        .focused($isNameFocused)
        .accessibilityLabel("이름, 필수")
    } header: {
      Text("이름")
    }
  }

  private var periodSection: some View {
    Section {
      periodRow("시작", value: model.draft.from, field: .from)
      if expanded == .from {
        wheel(selection: $model.draft.from, label: "시작")
      }
      Toggle("진행 중", isOn: inProgress)
      if let to = model.draft.to {
        periodRow("끝", value: to, field: .to)
        if expanded == .to {
          wheel(
            selection: Binding(get: { model.draft.to ?? to }, set: { model.draft.to = $0 }),
            label: "끝")
        }
      }
    } header: {
      Text("작업 기간")
    } footer: {
      if model.draft.isBackwards {
        Text("끝은 시작과 같은 달이거나 그 뒤여야 해요").foregroundStyle(Color(.danger))
      }
    }
  }

  private var inProgress: Binding<Bool> {
    Binding(
      get: { model.draft.to == nil },
      set: { isOn in
        animate {
          model.setInProgress(isOn)
          if expanded == .to { expanded = nil }
        }
        model.errorMessage = nil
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
    .onChange(of: selection.wrappedValue) { model.errorMessage = nil }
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
      ForEach(model.draft.relatedApps, id: \.url) { app in
        RelatedAppLabel(app: app, iconSize: 34)
          .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
              model.removeApp(url: app.url)
            } label: {
              Label("빼기", systemImage: "minus.circle")
            }
          }
      }
      if model.draft.relatedApps.count < ProjectLimits.items {
        addRow("앱 추가") { adding = .app }
      }
    } header: {
      Text("관련 앱")
    }
  }

  private var repositoriesSection: some View {
    Section {
      ForEach(model.draft.repositories, id: \.fullName) { repository in
        RepositoryLabel(
          repository: model.counter.shown(repository),
          isCounting: model.counter.isCounting(repository.fullName),
          countFailed: model.counter.isCounted(repository.fullName)
            && !model.counter.shown(repository).hasAnyCount
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
          Button(role: .destructive) {
            model.removeRepository(fullName: repository.fullName)
          } label: {
            Label("빼기", systemImage: "minus.circle")
          }
        }
      }
      if model.draft.repositories.count < ProjectLimits.items {
        addRow("저장소 추가") { adding = .repository }
      }
      if connected, !model.recountNames.isEmpty, !model.counterIsBusy {
        Button(model.counter.failure != nil || model.anyCounted ? "기여 수 다시 세기" : "기여 수 세기") {
          model.counter.recount(model.recountNames)
        }
      }
    } header: {
      Text("GitHub 저장소")
    } footer: {
      if let note = model.countNote { Text(note) }
    }
  }

  private func addRow(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label(title, systemImage: "plus.circle")
        .foregroundStyle(Color.accentColor)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
  }

  // MARK: 저장 · 지우기

  private func save() async {
    if await model.save(using: projects) { dismiss() }
  }

  private func remove(_ project: Project) async {
    if await model.remove(project, using: projects) { dismiss() }
  }
}
