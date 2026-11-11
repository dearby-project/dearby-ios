import AuthenticationServices
import SwiftUI

/// GitHub 저장소 추가 시트. 위의 구분으로 `GitHub에서 고르기`와 `직접 입력`을 오간다.
/// * 직접 입력: `소유자/저장소`를 서버와 같은 규칙으로 먼저 보고, 이미 넣은 저장소(대소문자 무시)는 넣지 않는다
/// * 고르기: 연결한 GitHub 계정의 공개 저장소(최근 push 순, 100개씩)를 여러 개 골라 한 번에 넣는다. 위 검색 칸은 `소유자/저장소`에 든 글자로 거르고,
///   검색하는 동안 남은 쪽을 5쪽까지 이어 받는다. GitHub를 연결하지 않았으면 `GitHub 연결하고 가져오기`(client id 설정이 있을 때만),
///   GitHub App 설정이 있으면 `비공개 · 조직 저장소 더 가져오기`가 맨 위에 합친다
/// * 내 역할은 고르지 않는다(서버가 저장할 때 GitHub 기록으로 정한다). 남은 자리(10개 상한)까지만 고를 수 있다
/// GitHub 쪽 진입은 연결돼 있거나 연결할 client id 설정이 있을 때만 보이고, 아니면 직접 입력만 보인다(로그인의 Google · 디스코드 숨김과 같다)
struct RepositoryAddSheet: View {
  let added: [String]
  let onAdd: ([String]) -> Void

  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss
  @Environment(\.webAuthenticationSession) private var webAuthenticationSession

  enum Mode: Hashable {
    case pick, manual
  }

  /// 사용자가 고른 방법. 고르기 전에는 GitHub 쪽을 쓸 수 있으면 고르기, 아니면 직접 입력
  @State private var chosenMode: Mode?
  @State private var model: RepositoryAddModel

  init(added: [String], onAdd: @escaping ([String]) -> Void) {
    self.added = added
    self.onAdd = onAdd
    _model = State(initialValue: RepositoryAddModel(added: added))
  }

  private var connected: Bool { profile.status.loadedProfile?.isGitHubConnected == true }
  private var showsPick: Bool { connected || model.canConnect }
  private var canGrant: Bool {
    connected && model.config.githubAppClientID != nil && !model.grantDisabled
  }

  private var activeMode: Mode { showsPick ? (chosenMode ?? .pick) : .manual }

  var body: some View {
    EntrySheetFrame(
      title: "저장소 추가",
      saveTitle: activeMode == .pick && !model.chosen.isEmpty ? "\(model.chosen.count)개 추가" : "추가",
      hasChanges: !model.trimmedManual.isEmpty || !model.chosen.isEmpty,
      canSave: activeMode == .pick
        ? !model.chosen.isEmpty
        : (!model.trimmedManual.isEmpty && model.manualProblem == nil),
      isBusy: model.isWorking || profile.isUpdating,
      errorMessage: nil,
      detents: [.large],
      onSave: {
        // 고르기에서 체크한 뒤 직접 입력으로 바꿔 넣어도 체크한 것을 버리지 않는다
        onAdd(model.namesToAdd(picking: activeMode == .pick))
        dismiss()
      }
    ) {
      if showsPick {
        Section {
          Picker("추가 방법", selection: Binding(get: { activeMode }, set: { chosenMode = $0 })) {
            Text("GitHub에서 고르기").tag(Mode.pick)
            Text("직접 입력").tag(Mode.manual)
          }
          .pickerStyle(.segmented)
          .labelsHidden()
          .accessibilityLabel("추가 방법")
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
      }
      if activeMode == .pick { pickSections } else { manualSection }
    }
    .task(id: loadKey) {
      if activeMode == .pick, connected {
        await model.loadFirstPage(using: session, profile: profile)
      }
    }
    .task(id: SearchProgress(pages: model.catalog.pagesLoaded, searching: !model.query.isEmpty)) {
      await model.loadMoreWhileSearching(using: session, connected: connected)
    }
    .onChange(of: model.manualName) { model.fixManualName() }
    .onChange(of: profile.status) { _, _ in
      // 프로필이 사라졌다: 이 시트가 쓸 수 있는 것이 없다
      if profile.status == .missing { dismiss() }
    }
  }

  // MARK: 직접 입력

  private var manualSection: some View {
    Section {
      HStack(spacing: 0) {
        Text("github.com/")
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
        TextField("소유자/저장소", text: $model.manualName)
          .keyboardType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("저장소, 소유자 슬래시 저장소")
      }
    } header: {
      Text("저장소")
    } footer: {
      if let problem = model.manualProblem { Text(problem).foregroundStyle(Color(.danger)) }
    }
  }

  // MARK: 고르기

  @ViewBuilder
  private var pickSections: some View {
    if !connected {
      Section {
        Button {
          Task { await connect() }
        } label: {
          Label {
            Text(model.isWorking ? "GitHub 연결하는 중" : "GitHub 연결하고 가져오기")
          } icon: {
            Image(.logoGitHub).resizable().scaledToFit().frame(width: 20, height: 20)
          }
        }
        .disabled(model.isWorking)
      } footer: {
        if let notice = model.notice { Text(notice).foregroundStyle(Color(.danger)) }
      }
    } else {
      listSections
      grantSection
    }
  }

  @ViewBuilder
  private var listSections: some View {
    if model.catalog.isLoadingFirst || (!model.catalog.isLoaded && model.catalog.firstError == nil)
    {
      Section {
        ProgressView().frame(maxWidth: .infinity).accessibilityLabel("저장소를 불러오는 중")
      }
    } else if let error = model.catalog.firstError, model.catalog.items.isEmpty {
      Section {
        Text(ProjectFailure.githubMessage(for: error, step: .list)).foregroundStyle(Color(.danger))
        Button("다시 시도") { Task { await model.retryFirst(using: session) } }
      }
    } else {
      if !model.catalog.items.isEmpty {
        Section {
          Label {
            TextField("저장소 검색", text: $model.query)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .submitLabel(.search)
              .accessibilityLabel("저장소 검색")
          } icon: {
            Image(systemName: "magnifyingglass").foregroundStyle(Color(.textSecondary))
          }
        }
        Section {
          ForEach(model.visible, id: \.fullName) { repository in pickRow(repository) }
        } header: {
          Text("넣을 저장소를 골라 주세요(\(model.remaining)개까지)")
        } footer: {
          VStack(alignment: .leading, spacing: 4) {
            if let status = model.searchStatus { Text(status) }
            if let error = model.catalog.firstError {
              Text(ProjectFailure.githubMessage(for: error, step: .list)).foregroundStyle(
                Color(.danger))
            }
          }
        }
      } else {
        Section { Text("가져올 공개 저장소가 없어요") }
      }
      if model.catalog.hasNextPage {
        Section {
          Button(model.catalog.isLoadingMore ? "불러오는 중" : "저장소 더 보기") {
            Task { await model.loadNextPage(using: session) }
          }
          .disabled(model.catalog.isLoadingMore)
        } footer: {
          if let error = model.catalog.moreError {
            Text(ProjectFailure.githubMessage(for: error, step: .list)).foregroundStyle(
              Color(.danger))
          }
        }
      }
    }
  }

  private func pickRow(_ repository: GitHubRepositorySummary) -> some View {
    let isAdded = ProjectInput.isRepositoryAdded(repository.fullName, in: added)
    let isChosen = model.chosen.contains(repository.fullName)
    let isFull = model.chosen.count >= model.remaining
    return Button {
      model.toggle(repository.fullName)
    } label: {
      HStack(spacing: 12) {
        Image(systemName: isChosen || isAdded ? "checkmark.circle.fill" : "circle")
          .foregroundStyle(isChosen ? Color.accentColor : Color(.textSecondary))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          HStack(spacing: 4) {
            Text(repository.fullName).lineLimit(1)
            if repository.private {
              Image(systemName: "lock.fill").font(.footnote)
                .foregroundStyle(Color(.textSecondary)).accessibilityHidden(true)
            }
          }
          if let detail = detail(of: repository, isAdded: isAdded) {
            Text(detail).font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
          }
        }
        Spacer(minLength: 0)
      }
      .contentShape(.rect)
    }
    .foregroundStyle(Color(.textPrimary))
    .disabled(isAdded || (isFull && !isChosen))
    .accessibilityLabel(
      [repository.fullName, repository.private ? "비공개" : nil, repository.fork ? "포크" : nil]
        .compactMap { $0 }.joined(separator: ", ")
    )
    .accessibilityValue(isAdded ? "이미 넣음" : isChosen ? "선택됨" : "선택 안 됨")
    .accessibilityAddTraits(isChosen ? .isSelected : [])
  }

  private func detail(of repository: GitHubRepositorySummary, isAdded: Bool) -> String? {
    var parts: [String] = []
    if isAdded { parts.append("이미 넣었어요") }
    if repository.fork { parts.append("포크") }
    if repository.private { parts.append("비공개") }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }

  // MARK: 비공개 · 조직 저장소

  @ViewBuilder
  private var grantSection: some View {
    if canGrant || model.notice != nil {
      Section {
        if canGrant {
          Button {
            Task { await grant() }
          } label: {
            Label {
              Text(
                model.isWorking
                  ? "비공개 · 조직 저장소 가져오는 중"
                  : model.catalog.granted == nil
                    ? "비공개 · 조직 저장소 더 가져오기" : "비공개 · 조직 저장소 다시 가져오기")
            } icon: {
              Image(.logoGitHub).resizable().scaledToFit().frame(width: 20, height: 20)
            }
          }
          .disabled(model.isWorking)
        }
        if canGrant, model.catalog.granted != nil,
          let name = model.config.githubAppName,
          let url = GitHubAuthorization.installURL(appName: name)
        {
          Link("GitHub에서 저장소 고르기", destination: url)
        }
      } footer: {
        VStack(alignment: .leading, spacing: 4) {
          if let notice = model.notice { Text(notice).foregroundStyle(Color(.danger)) }
          if let status = model.grantStatus { Text(status) }
        }
      }
    }
  }

  // MARK: 동작

  /// 고르기에 들어갈 때 공개 목록의 첫 쪽을 받는다(GitHub를 연결하는 순간에도 다시 돈다)
  private var loadKey: String { "\(activeMode == .pick)-\(connected)" }

  private func connect() async {
    if await model.connect(using: webAuthenticationSession, profile: profile) { dismiss() }
  }

  private func grant() async {
    if await model.grant(using: webAuthenticationSession, session: session, profile: profile) {
      dismiss()
    }
  }
}

/// 검색 중 이어 받기를 다시 돌릴 때를 가르는 값
/// 읽어 온 쪽 수와 검색 여부만 담는다(로딩 · 오류 상태를 넣으면 이어 받기를 시작하는 순간 값이 바뀌어 작업이 스스로 취소된다)
private struct SearchProgress: Hashable {
  let pages: Int
  let searching: Bool
}
