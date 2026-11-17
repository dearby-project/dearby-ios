import SwiftUI

/// 프로필 수정(시안 ㉗-b, 설정 맨 위 카드와 내 프로필의 `수정`에서 push): 사진 원과 사진 바꾸기 → 핸들 → 기본(닉네임 · 실명 · 직업 줄 · 소개와 소개 공개) →
/// 연락처 → SNS → 링크. 직업 줄은 직업 화면(`ProfileJobView`)으로 가고, 거기서 고를 때마다 바로 저장한다.
/// * 사진은 고르는 즉시 올려 저장한다(`ProfilePhotoModel`, 완료와 따로)
/// * 이름 · 소개와 소개 공개 스위치는 이 화면의 초안이고 `완료`가 한 번에 저장한다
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
            .buttonStyle(.dearby())
        }
      case .missing:
        ContentUnavailableView("프로필이 없어요", systemImage: "person.crop.circle")
      case .unknown, .loading:
        ProgressView()
      }
    }
    .dearbyLeadingTitle("프로필 수정")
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

private struct ProfileEditForm: View {
  let profile: MyProfile
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var store
  @Environment(ProjectsStore.self) private var projects
  @Environment(\.dismiss) private var dismiss

  @State private var model: ProfileEditModel
  @State private var photo = ProfilePhotoModel()
  @State private var sheet: ProfileEditSheet?
  @State private var isConfirmingCancel = false
  @State private var deletingProject: Project?

  init(profile: MyProfile) {
    self.profile = profile
    _model = State(initialValue: ProfileEditModel(profile: profile))
  }

  private var isBusy: Bool {
    model.isSaving || photo.isWorking || store.isUpdating || projects.isUpdating
  }
  private var canSave: Bool { model.hasName && !isBusy }
  /// 알림에 보일 저장 실패(이 화면의 저장과 사진 올리기)
  private var failure: String? { model.failure ?? photo.failure }

  var body: some View {
    List {
      ProfilePhotoSection(
        name: model.draft.name, imageURL: URL.web(profile.imageUrl),
        hasPhoto: profile.imageUrl != nil, canChange: !photo.isUnavailable,
        onPick: { photo.change(to: $0, session: session, profile: store) },
        onRemove: { photo.remove(profile: store) })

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

      ProfileEntrySections(
        profile: profile, sheet: $sheet,
        onSwipeDelete: { model.delete($0, using: store) { dismiss() } })

      ProjectEditSection(
        status: projects.status, sheet: $sheet, onSwipeDelete: { deletingProject = $0 },
        reload: { Task { await projects.load() } })
    }
    .dearbyInsetList()
    .disabled(isBusy)
    .overlay {
      if isBusy { ProgressView() }
    }
    .dearbyToast($photo.toast)
    .navigationBarBackButtonHidden(true)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button {
          if model.isDirty { isConfirmingCancel = true } else { dismiss() }
        } label: {
          DearbyToolbarLabel("취소")
        }
        .disabled(isBusy)
      }
      .sharedBackgroundVisibility(.hidden)
      ToolbarItem(placement: .confirmationAction) {
        Button {
          model.save(using: store) { dismiss() }
        } label: {
          DearbyToolbarLabel("완료")
        }
        .disabled(!canSave)
      }
      .sharedBackgroundVisibility(.hidden)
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
      Button("지우기", role: .destructive) {
        model.deleteProject(project, using: projects) { dismiss() }
      }
    } message: { project in
      Text("\(project.name)\n지운 프로젝트는 되돌릴 수 없어요")
    }
    .alert("저장하지 못했어요", isPresented: failureBinding, presenting: failure) { _ in
      if model.failure == nil, photo.canRetry {
        Button("다시 시도") { photo.retry(session: session, profile: store) }
      }
      Button("확인", role: .cancel) {}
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
      fieldRow("닉네임 *", accessibility: "닉네임, 필수") {
        TextField("닉네임", text: $model.draft.name)
      }
      // 실명은 본인만 본다(공개 스위치가 없다). 명함에 담아 건넸을 때만 그 명함을 받은 사람에게 보인다
      fieldRow("실명 · 본인만 봐요", accessibility: "실명, 선택. 본인만 보고 명함에 담았을 때만 상대에게 보여요") {
        TextField("명함에 담았을 때만 보여요", text: $model.draft.realName)
          .textContentType(.name)
      }
      NavigationLink {
        ProfileJobView()
      } label: {
        LabeledContent("직업") {
          if let summary = ProfileJobText.summary(for: profile) {
            Text(summary).foregroundStyle(Color(.textSecondary)).lineLimit(1)
          }
        }
      }
      fieldRow(
        "소개", accessibility: "소개", isPublic: $model.draft.bioPublic, isEmpty: model.isEmpty(\.bio)
      ) {
        TextField("3줄까지", text: $model.draft.bio, axis: .vertical)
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
    .onChange(of: model.draft.name) { model.fixName() }
    .onChange(of: model.draft.realName) { model.fixRealName() }
    .onChange(of: model.draft.bio) { model.fixBio() }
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
          .dearbyText(.caption)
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
    Binding(
      get: { failure != nil },
      set: {
        if !$0 {
          model.failure = nil
          photo.failure = nil
        }
      })
  }

  private var deletingBinding: Binding<Bool> {
    Binding(get: { deletingProject != nil }, set: { if !$0 { deletingProject = nil } })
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
