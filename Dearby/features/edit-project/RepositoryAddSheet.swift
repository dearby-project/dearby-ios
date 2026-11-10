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
  @State private var manualName = ""
  @State private var chosen: [String] = []
  @State private var query = ""
  @State private var catalog = GitHubRepositoryCatalog()
  @State private var isWorking = false
  @State private var notice: String?
  /// 서버가 그 기능을 꺼 두었다고 답했다(이 시트가 열려 있는 동안 버튼을 숨긴다)
  @State private var connectDisabled = false
  @State private var grantDisabled = false

  private let config = AppConfig.current

  private var connected: Bool { profile.status.loadedProfile?.isGitHubConnected == true }
  private var canConnect: Bool { config.githubClientID != nil && !connectDisabled }
  private var showsPick: Bool { connected || canConnect }
  private var canGrant: Bool { connected && config.githubAppClientID != nil && !grantDisabled }
  private var remaining: Int { max(ProjectLimits.items - added.count, 0) }

  private var trimmedManual: String { manualName.trimmingCharacters(in: .whitespacesAndNewlines) }

  private var manualProblem: String? {
    guard !trimmedManual.isEmpty else { return nil }
    if !ProjectInput.isRepositoryName(trimmedManual) { return "소유자/저장소 모양으로 넣어 주세요" }
    if ProjectInput.isRepositoryAdded(trimmedManual, in: added) { return "이미 넣은 저장소예요" }
    return nil
  }

  private var activeMode: Mode { showsPick ? (chosenMode ?? .pick) : .manual }

  var body: some View {
    EntrySheetFrame(
      title: "저장소 추가",
      saveTitle: activeMode == .pick && !chosen.isEmpty ? "\(chosen.count)개 추가" : "추가",
      hasChanges: !trimmedManual.isEmpty || !chosen.isEmpty,
      canSave: activeMode == .pick
        ? !chosen.isEmpty : (!trimmedManual.isEmpty && manualProblem == nil),
      isBusy: isWorking || profile.isUpdating,
      errorMessage: nil,
      detents: [.large],
      onSave: {
        // 고르기에서 체크한 뒤 직접 입력으로 바꿔 넣어도 체크한 것을 버리지 않는다
        onAdd(activeMode == .pick ? chosen : chosen + [trimmedManual])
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
      if activeMode == .pick, connected { await loadFirstPage() }
    }
    .task(id: SearchProgress(pages: catalog.pagesLoaded, searching: !query.isEmpty)) {
      await loadMoreWhileSearching()
    }
    .onChange(of: manualName) { _, text in
      let fixed = ProfileInput.line(text, max: 140)
      if fixed != text { manualName = fixed }
    }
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
        TextField("소유자/저장소", text: $manualName)
          .keyboardType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .accessibilityLabel("저장소, 소유자 슬래시 저장소")
      }
    } header: {
      Text("저장소")
    } footer: {
      if let manualProblem { Text(manualProblem).foregroundStyle(Color(.danger)) }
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
            Text(isWorking ? "GitHub 연결하는 중" : "GitHub 연결하고 가져오기")
          } icon: {
            Image(.logoGitHub).resizable().scaledToFit().frame(width: 20, height: 20)
          }
        }
        .disabled(isWorking)
      } footer: {
        if let notice { Text(notice).foregroundStyle(Color(.danger)) }
      }
    } else {
      listSections
      grantSection
    }
  }

  private var visible: [GitHubRepositorySummary] {
    let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let items = catalog.items
    return needle.isEmpty ? items : items.filter { $0.fullName.lowercased().contains(needle) }
  }

  @ViewBuilder
  private var listSections: some View {
    if catalog.isLoadingFirst || (!catalog.isLoaded && catalog.firstError == nil) {
      Section {
        ProgressView().frame(maxWidth: .infinity).accessibilityLabel("저장소를 불러오는 중")
      }
    } else if let error = catalog.firstError, catalog.items.isEmpty {
      Section {
        Text(ProjectFailure.githubMessage(for: error, step: .list)).foregroundStyle(Color(.danger))
        Button("다시 시도") { Task { await catalog.retryFirst(using: session) } }
      }
    } else {
      if !catalog.items.isEmpty {
        Section {
          Label {
            TextField("저장소 검색", text: $query)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .submitLabel(.search)
              .accessibilityLabel("저장소 검색")
          } icon: {
            Image(systemName: "magnifyingglass").foregroundStyle(Color(.textSecondary))
          }
        }
        Section {
          ForEach(visible, id: \.fullName) { repository in pickRow(repository) }
        } header: {
          Text("넣을 저장소를 골라 주세요(\(remaining)개까지)")
        } footer: {
          VStack(alignment: .leading, spacing: 4) {
            if let status = searchStatus { Text(status) }
            if let error = catalog.firstError {
              Text(ProjectFailure.githubMessage(for: error, step: .list)).foregroundStyle(
                Color(.danger))
            }
          }
        }
      } else {
        Section { Text("가져올 공개 저장소가 없어요") }
      }
      if catalog.hasNextPage {
        Section {
          Button(catalog.isLoadingMore ? "불러오는 중" : "저장소 더 보기") {
            Task { await catalog.loadNextPage(using: session) }
          }
          .disabled(catalog.isLoadingMore)
        } footer: {
          if let error = catalog.moreError {
            Text(ProjectFailure.githubMessage(for: error, step: .list)).foregroundStyle(
              Color(.danger))
          }
        }
      }
    }
  }

  private var searchStatus: String? {
    guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, visible.isEmpty else {
      return nil
    }
    if catalog.isLoadingMore { return "저장소를 더 불러와 찾는 중이에요" }
    return catalog.hasNextPage
      ? "불러온 저장소에는 없어요. 더 보기로 이어 찾거나 직접 입력해 주세요" : "찾는 저장소가 없어요. 직접 입력해 주세요"
  }

  private func pickRow(_ repository: GitHubRepositorySummary) -> some View {
    let isAdded = ProjectInput.isRepositoryAdded(repository.fullName, in: added)
    let isChosen = chosen.contains(repository.fullName)
    let isFull = chosen.count >= remaining
    return Button {
      if isChosen {
        chosen.removeAll { $0 == repository.fullName }
      } else if !isFull {
        chosen.append(repository.fullName)
      }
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
    if canGrant || notice != nil {
      Section {
        if canGrant {
          Button {
            Task { await grant() }
          } label: {
            Label {
              Text(
                isWorking
                  ? "비공개 · 조직 저장소 가져오는 중"
                  : catalog.granted == nil
                    ? "비공개 · 조직 저장소 더 가져오기" : "비공개 · 조직 저장소 다시 가져오기")
            } icon: {
              Image(.logoGitHub).resizable().scaledToFit().frame(width: 20, height: 20)
            }
          }
          .disabled(isWorking)
        }
        if canGrant, catalog.granted != nil,
          let name = config.githubAppName, let url = GitHubAuthorization.installURL(appName: name)
        {
          Link("GitHub에서 저장소 고르기", destination: url)
        }
      } footer: {
        VStack(alignment: .leading, spacing: 4) {
          if let notice { Text(notice).foregroundStyle(Color(.danger)) }
          if let status = grantStatus { Text(status) }
        }
      }
    }
  }

  private var grantStatus: String? {
    guard let granted = catalog.granted else { return nil }
    if catalog.grantedTruncated {
      return "일부만 가져왔어요(\(granted.count)개). 목록에 없는 저장소는 직접 입력해 주세요"
    }
    return granted.isEmpty
      ? "Dearby GitHub App에 내어 준 저장소가 없어요. GitHub에서 앱을 설치하고 저장소를 고른 뒤 다시 가져와 주세요"
      : "Dearby GitHub App에 내어 준 저장소 \(granted.count)개를 가져왔어요"
  }

  // MARK: 동작

  /// 고르기에 들어갈 때 공개 목록의 첫 쪽을 받는다(GitHub를 연결하는 순간에도 다시 돈다)
  private var loadKey: String { "\(activeMode == .pick)-\(connected)" }

  private func loadFirstPage() async {
    await catalog.loadFirst(using: session)
    if let error = catalog.firstError, ProjectFailure.isGitHubDisconnected(error) {
      // 다른 곳에서 GitHub를 끊었다: 프로필을 다시 받아 버튼이 "연결하고 가져오기"가 되게 한다
      await profile.load()
    }
    if let error = catalog.firstError, ProjectFailure.isProviderDisabled(error) {
      connectDisabled = true
    }
  }

  /// 검색하는 동안 남은 쪽을 상한까지 하나씩 이어 받는다. 실패하면 멈추고 `저장소 더 보기`로 다시 받는다
  private func loadMoreWhileSearching() async {
    guard !query.isEmpty, connected, catalog.hasNextPage, !catalog.isLoadingMore,
      catalog.moreError == nil, catalog.pagesLoaded < GitHubRepositoryCatalog.searchPageLimit
    else { return }
    await catalog.loadNextPage(using: session)
  }

  /// 누른 자리에서 바로 인증 브라우저를 연다(대화상자가 닫히는 중에 열면 실패할 수 있다)
  private func connect() async {
    guard let clientID = config.githubClientID, !isWorking else { return }
    isWorking = true
    notice = nil
    defer { isWorking = false }
    let authorization = GitHubAuthorization.connect(clientID: clientID)
    do {
      let code = try await webAuthenticationSession.code(for: authorization)
      try await profile.connectGitHub(
        code: code, codeVerifier: authorization.codeVerifier,
        redirectURI: authorization.redirectURI)
    } catch OAuthError.cancelled {
    } catch OAuthError.invalidCallback {
      notice = "GitHub 확인을 받지 못했어요. 다시 시도해 주세요"
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      notice = ProjectFailure.githubMessage(for: error, step: .connect)
      if ProjectFailure.isProviderDisabled(error) { connectDisabled = true }
    }
  }

  private func grant() async {
    guard let clientID = config.githubAppClientID, !isWorking else { return }
    isWorking = true
    notice = nil
    defer { isWorking = false }
    let authorization = GitHubAuthorization.grant(clientID: clientID)
    do {
      let code = try await webAuthenticationSession.code(for: authorization)
      try await catalog.importGranted(
        code: code, codeVerifier: authorization.codeVerifier,
        redirectURI: authorization.redirectURI, using: session)
    } catch OAuthError.cancelled {
    } catch OAuthError.invalidCallback {
      notice = "GitHub 확인을 받지 못했어요. 다시 시도해 주세요"
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      notice = ProjectFailure.githubMessage(for: error, step: .grant)
      if ProjectFailure.isProviderDisabled(error) { grantDisabled = true }
      if ProjectFailure.isGitHubDisconnected(error) { await profile.load() }
    }
  }
}

/// 검색 중 이어 받기를 다시 돌릴 때를 가르는 값
/// 읽어 온 쪽 수와 검색 여부만 담는다(로딩 · 오류 상태를 넣으면 이어 받기를 시작하는 순간 값이 바뀌어 작업이 스스로 취소된다)
private struct SearchProgress: Hashable {
  let pages: Int
  let searching: Bool
}
