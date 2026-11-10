import SwiftUI

/// 프로필 수정(시안 ㉗-b, 설정 맨 위 카드와 내 프로필의 `수정`에서 push): 이니셜 원 → 핸들 → 기본(이름 · 직업 · 소개와 직업 · 소개 공개) →
/// 연락처 → SNS → 링크. 사진 바꾸기는 업로드가 붙은 뒤에 더한다(지금 원은 누를 수 없다).
/// * 이름 · 직업 · 소개와 공개 스위치 둘은 이 화면의 초안이고 `완료`가 한 번에 저장한다(서버가 이 다섯 칸만 보낸다)
/// * 연락처 · SNS · 링크 항목은 줄을 누르면 열리는 시트에서 바로 저장한다(화면의 완료와 따로). 스와이프로도 지운다
/// * 편집 화면이라 뒤로 가기 대신 `취소 | 완료`를 둔다. 초안이 바뀌었으면 취소가 한 번 묻는다
struct ProfileEditView: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    Group {
      switch profile.status {
      case .loaded(let me):
        // 초안은 이 안의 @State라 프로필이 새로 와도(시트 저장) 같은 자리에서 이어진다
        ProfileEditForm(profile: me)
      case .failed:
        ContentUnavailableView {
          Label("프로필을 불러오지 못했어요", systemImage: "person.crop.circle")
        } actions: {
          Button("다시 불러오기") { Task { await profile.load() } }
            .buttonStyle(.borderedProminent)
        }
      case .missing:
        ContentUnavailableView("프로필이 없어요", systemImage: "person.crop.circle")
      case .unknown, .loading:
        ProgressView()
      }
    }
    .navigationTitle("프로필 수정")
    .navigationBarTitleDisplayMode(.inline)
    .toolbarVisibility(.hidden, for: .tabBar)
    // 설정에서 바로 들어왔거나 내 프로필 탭의 요청이 취소됐으면 프로젝트 목록을 아직 못 받았을 수 있다
    .task {
      if case .loaded = projects.status {} else { await projects.load() }
    }
    // 프로필이 사라졌다(항목 저장 중 404 등): 고칠 것이 없으니 닫는다
    .onChange(of: profile.status) { _, status in
      if status == .missing { dismiss() }
    }
  }
}

/// 열려 있는 시트
enum ProfileEditSheet: Identifiable {
  case handle
  case entry(ProfileEntryKind)
  case connected(ProfileService)
  /// 직접 넣은 링크를 고친다(주소로 찾는다)
  case link(String)
  case newLink
  /// 프로젝트를 고친다(연 때의 프로젝트를 들고 있어 다른 곳에서 지워져도 시트가 비지 않는다)
  case project(Project)
  case newProject

  var id: String {
    switch self {
    case .handle: "handle"
    case .entry(let kind): "entry-\(kind.apiType)"
    case .connected(let service): "connected-\(service.rawValue)"
    case .link(let url): "link-\(url)"
    case .newLink: "new-link"
    case .project(let project): "project-\(project.id)"
    case .newProject: "new-project"
    }
  }
}

/// 이름 · 직업 · 소개와 공개 둘의 초안
private struct Draft: Equatable {
  var name: String
  var job: String
  var jobPublic: Bool
  var bio: String
  var bioPublic: Bool

  init(_ profile: MyProfile) {
    name = profile.name
    job = profile.job ?? ""
    jobPublic = profile.jobPublic
    bio = profile.bio ?? ""
    bioPublic = profile.bioPublic
  }

  /// 앞뒤 공백을 지우고 값이 없는 직업 · 소개의 공개는 끈다(서버 규칙과 같다). 바뀐 것을 가를 때와 보낼 때 쓴다
  var normalized: Draft {
    var copy = self
    copy.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.job = job.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.bio = bio.trimmingCharacters(in: .whitespacesAndNewlines)
    if copy.job.isEmpty { copy.jobPublic = false }
    if copy.bio.isEmpty { copy.bioPublic = false }
    return copy
  }
}

private struct ProfileEditForm: View {
  let profile: MyProfile
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var store
  @Environment(ProjectsStore.self) private var projects
  @Environment(\.dismiss) private var dismiss

  @State private var draft: Draft
  @State private var baseline: Draft
  @State private var sheet: ProfileEditSheet?
  @State private var isSaving = false
  @State private var isConfirmingCancel = false
  @State private var failure: String?
  @State private var deletingProject: Project?

  init(profile: MyProfile) {
    self.profile = profile
    let start = Draft(profile).normalized
    _draft = State(initialValue: start)
    _baseline = State(initialValue: start)
  }

  private var isBusy: Bool { isSaving || store.isUpdating || projects.isUpdating }
  private var isDirty: Bool { draft.normalized != baseline }
  private var canSave: Bool { !draft.normalized.name.isEmpty && !isBusy }

  var body: some View {
    List {
      Section {
        DearbyAvatar(name: draft.name, diameter: 96, style: .section)
          .frame(maxWidth: .infinity)
      }
      .listRowBackground(Color.clear)

      Section {
        Button {
          sheet = .handle
        } label: {
          HStack(spacing: 12) {
            Image(systemName: "at")
              .foregroundStyle(Color.accentColor)
              .frame(width: 22)
              .accessibilityHidden(true)
            Text("핸들").foregroundStyle(Color(.textPrimary))
            Spacer(minLength: 8)
            Text("@\(profile.handle)").foregroundStyle(Color(.textSecondary))
            Image(systemName: "chevron.right")
              .font(.footnote.weight(.semibold))
              .foregroundStyle(Color(.textSecondary))
              .accessibilityHidden(true)
          }
          .contentShape(.rect)
        }
        .accessibilityLabel("핸들 @\(profile.handle)")
        .accessibilityHint("핸들 바꾸기 시트를 열어요")
      }
      .dearbyRowSurface()

      basicSection

      ProfileEntrySections(profile: profile, sheet: $sheet, onSwipeDelete: delete)

      ProjectEditSection(
        status: projects.status, sheet: $sheet, onSwipeDelete: { deletingProject = $0 },
        reload: { Task { await projects.load() } })
    }
    .dearbyInsetList()
    .disabled(isBusy)
    .overlay {
      if isBusy { ProgressView() }
    }
    .navigationBarBackButtonHidden(true)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("취소") {
          if isDirty { isConfirmingCancel = true } else { dismiss() }
        }
        .disabled(isBusy)
      }
      ToolbarItem(placement: .confirmationAction) {
        Button("완료") {
          isSaving = true
          Task { await save() }
        }
        .disabled(!canSave)
      }
    }
    .confirmationDialog(
      "수정한 내용을 저장하지 않고 닫을까요?", isPresented: $isConfirmingCancel, titleVisibility: .visible
    ) {
      Button("저장하지 않고 닫기", role: .destructive) { dismiss() }
    }
    .confirmationDialog(
      "프로젝트를 지울까요?", isPresented: deletingBinding, titleVisibility: .visible,
      presenting: deletingProject
    ) { project in
      Button("지우기", role: .destructive) { deleteProject(project) }
    } message: { project in
      Text("\(project.name)\n지운 프로젝트는 되돌릴 수 없어요")
    }
    .alert("저장하지 못했어요", isPresented: failureBinding, presenting: failure) { _ in
      Button("확인") {}
    } message: {
      Text($0)
    }
    .sheet(item: $sheet) { sheetContent($0) }
    // 로그아웃 · 탈퇴로 세션이 끝나면 푸시 링크가 사라지길 기대하지 않고 스스로 닫는다
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
  }

  // MARK: 기본

  private var basicSection: some View {
    Section {
      fieldRow("이름 *", accessibility: "이름, 필수") {
        TextField("이름", text: $draft.name)
      }
      fieldRow("직업", accessibility: "직업", isPublic: $draft.jobPublic, isEmpty: draftIsEmpty(\.job))
      {
        TextField("선택", text: $draft.job)
      }
      fieldRow("소개", accessibility: "소개", isPublic: $draft.bioPublic, isEmpty: draftIsEmpty(\.bio))
      {
        TextField("3줄까지", text: $draft.bio, axis: .vertical)
          .lineLimit(1...3)
      }
    } header: {
      HStack {
        Text("기본")
        Spacer()
        Text("공개")
          .frame(width: 51)
          .accessibilityHidden(true)
      }
    }
    .dearbyRowSurface()
    .onChange(of: draft.name) { _, text in
      let fixed = ProfileInput.line(text, max: ProfileLimits.name)
      if fixed != text { draft.name = fixed }
    }
    .onChange(of: draft.job) { _, text in
      let fixed = ProfileInput.line(text, max: ProfileLimits.job)
      if fixed != text { draft.job = fixed }
      // 값을 비우면 공개는 꺼진다(서버 규칙). 다시 넣으면 꺼진 채 시작한다
      if draftIsEmpty(\.job) { draft.jobPublic = false }
    }
    .onChange(of: draft.bio) { _, text in
      let fixed = ProfileInput.bio(text)
      if fixed != text { draft.bio = fixed }
      if draftIsEmpty(\.bio) { draft.bioPublic = false }
    }
  }

  private func draftIsEmpty(_ key: KeyPath<Draft, String>) -> Bool {
    draft[keyPath: key].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  /// 작은 라벨 위, 값 아래(시안 ㉗-b). 공개 스위치가 있는 줄은 오른쪽 끝에 둔다
  @ViewBuilder
  private func fieldRow<Field: View>(
    _ label: String, accessibility: String, isPublic: Binding<Bool>? = nil, isEmpty: Bool = false,
    @ViewBuilder field: () -> Field
  ) -> some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text(label)
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
        field()
          .accessibilityLabel(accessibility)
      }
      if let isPublic {
        Toggle("\(label) 공개", isOn: isPublic)
          .labelsHidden()
          .disabled(isEmpty)
      }
    }
  }

  // MARK: 저장

  private var failureBinding: Binding<Bool> {
    Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })
  }

  /// 부르기 전에 `isSaving`을 켜 둔다(Task가 돌기 전 또 눌리지 않게)
  private func save() async {
    defer { isSaving = false }
    guard isDirty else { return dismiss() }
    let next = draft.normalized
    do {
      try await store.update { _ in
        ProfilePatch(
          name: next.name, job: next.job, jobPublic: next.jobPublic, bio: next.bio,
          bioPublic: next.bioPublic)
      }
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      fail(error)
    }
  }

  /// 줄을 밀어서 지운다. 밀어 나온 빨간 버튼을 누르는 것이 확인이다
  private func delete(_ change: ProfileEntryDeletion) {
    isSaving = true
    Task {
      defer { isSaving = false }
      do {
        try await store.update { latest in
          switch change {
          case .entry(let kind): ProfileEditing.setting(nil, for: kind, in: latest)
          case .link(let url): ProfileEditing.settingLink(nil, replacing: url, in: latest)
          }
        }
      } catch SessionError.signedOut {
        dismiss()
      } catch {
        fail(error)
      }
    }
  }

  private var deletingBinding: Binding<Bool> {
    Binding(get: { deletingProject != nil }, set: { if !$0 { deletingProject = nil } })
  }

  /// 프로젝트를 지운다. 이미 없으면(404) 지운 것으로 보고, 내 것이 아니면(403) 목록을 다시 받아 맞춘다
  private func deleteProject(_ project: Project) {
    isSaving = true
    Task {
      defer { isSaving = false }
      do {
        try await projects.delete(id: project.id)
      } catch SessionError.signedOut {
        dismiss()
      } catch {
        if ProjectFailure.isProjectGone(error) {
          await projects.load()
        } else {
          failure = ProjectFailure.saveMessage(for: error)
        }
      }
    }
  }

  private func fail(_ error: Error) {
    if ProfileSaveFailure.isProfileGone(error) {
      Task {
        await store.load()
        dismiss()
      }
    } else {
      failure = ProfileSaveFailure.message(for: error)
    }
  }

  // MARK: 시트

  @ViewBuilder
  private func sheetContent(_ sheet: ProfileEditSheet) -> some View {
    switch sheet {
    case .handle:
      ChangeHandleSheet(current: profile.handle)
    case .entry(let kind):
      ProfileEntrySheet(kind: kind, existing: ProfileEditing.item(for: kind, in: profile))
    case .connected(let service):
      if let item = ProfileEditing.item(for: .service(service), in: profile) {
        ConnectedEntrySheet(service: service, item: item)
      }
    case .link(let url):
      if let link = profile.links.first(where: { $0.url == url }) {
        ProfileLinkSheet(original: link)
      }
    case .newLink:
      ProfileLinkSheet(original: nil)
    case .project(let project):
      ProjectSheet(original: project, session: session)
    case .newProject:
      ProjectSheet(original: nil, session: session)
    }
  }
}
