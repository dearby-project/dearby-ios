import AuthenticationServices
import Observation
import SwiftUI

/// `RepositoryAddSheet`의 입력 · 고른 저장소 · GitHub 연결과 가져오기 흐름.
/// 화면 상태(추가 방법 구분)와 닫기는 시트가 맡고, 세션 종료는 반환값으로 알려 시트가 닫게 한다
@Observable
final class RepositoryAddModel {
  /// 이 시트를 연 때 이미 넣은 저장소
  let added: [String]

  var manualName = ""
  var chosen: [String] = []
  var query = ""
  private(set) var catalog = GitHubRepositoryCatalog()
  private(set) var isWorking = false
  private(set) var notice: String?
  /// 서버가 그 기능을 꺼 두었다고 답했다(이 시트가 열려 있는 동안 버튼을 숨긴다)
  private(set) var connectDisabled = false
  private(set) var grantDisabled = false

  let config = AppConfig.current

  init(added: [String]) {
    self.added = added
  }

  // MARK: 파생 값

  var canConnect: Bool { config.githubClientID != nil && !connectDisabled }
  var remaining: Int { max(ProjectLimits.items - added.count, 0) }
  var trimmedManual: String { manualName.trimmingCharacters(in: .whitespacesAndNewlines) }

  var manualProblem: String? {
    guard !trimmedManual.isEmpty else { return nil }
    if !ProjectInput.isRepositoryName(trimmedManual) { return "소유자/저장소 모양으로 넣어 주세요" }
    if ProjectInput.isRepositoryAdded(trimmedManual, in: added) { return "이미 넣은 저장소예요" }
    return nil
  }

  var visible: [GitHubRepositorySummary] {
    let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    let items = catalog.items
    return needle.isEmpty ? items : items.filter { $0.fullName.lowercased().contains(needle) }
  }

  var searchStatus: String? {
    guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, visible.isEmpty else {
      return nil
    }
    if catalog.isLoadingMore { return "저장소를 더 불러와 찾는 중이에요" }
    return catalog.hasNextPage
      ? "불러온 저장소에는 없어요. 더 보기로 이어 찾거나 직접 입력해 주세요" : "찾는 저장소가 없어요. 직접 입력해 주세요"
  }

  var grantStatus: String? {
    guard let granted = catalog.granted else { return nil }
    if catalog.grantedTruncated {
      return "일부만 가져왔어요(\(granted.count)개). 목록에 없는 저장소는 직접 입력해 주세요"
    }
    return granted.isEmpty
      ? "Dearby GitHub App에 내어 준 저장소가 없어요. GitHub에서 앱을 설치하고 저장소를 고른 뒤 다시 가져와 주세요"
      : "Dearby GitHub App에 내어 준 저장소 \(granted.count)개를 가져왔어요"
  }

  /// 고르기에서 체크한 뒤 직접 입력으로 바꿔 넣어도 체크한 것을 버리지 않는다
  func namesToAdd(picking: Bool) -> [String] {
    picking ? chosen : chosen + [trimmedManual]
  }

  // MARK: 입력

  func fixManualName() {
    let fixed = ProfileInput.line(manualName, max: 140)
    if fixed != manualName { manualName = fixed }
  }

  func toggle(_ fullName: String) {
    if chosen.contains(fullName) {
      chosen.removeAll { $0 == fullName }
    } else if chosen.count < remaining {
      chosen.append(fullName)
    }
  }

  // MARK: 불러오기

  /// 고르기에 들어갈 때 공개 목록의 첫 쪽을 받는다(GitHub를 연결하는 순간에도 다시 돈다)
  func loadFirstPage(using session: SessionStore, profile: MyProfileStore) async {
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
  func loadMoreWhileSearching(using session: SessionStore, connected: Bool) async {
    guard !query.isEmpty, connected, catalog.hasNextPage, !catalog.isLoadingMore,
      catalog.moreError == nil, catalog.pagesLoaded < GitHubRepositoryCatalog.searchPageLimit
    else { return }
    await catalog.loadNextPage(using: session)
  }

  func retryFirst(using session: SessionStore) async {
    await catalog.retryFirst(using: session)
  }

  func loadNextPage(using session: SessionStore) async {
    await catalog.loadNextPage(using: session)
  }

  // MARK: 연결 · 가져오기

  /// 누른 자리에서 바로 인증 브라우저를 연다(대화상자가 닫히는 중에 열면 실패할 수 있다).
  /// 세션이 끝났으면 true
  func connect(
    using web: WebAuthenticationSession, profile: MyProfileStore
  ) async -> Bool {
    guard let clientID = config.githubClientID, !isWorking else { return false }
    isWorking = true
    notice = nil
    defer { isWorking = false }
    let authorization = GitHubAuthorization.connect(clientID: clientID)
    do {
      let code = try await web.code(for: authorization)
      try await profile.connectGitHub(
        code: code, codeVerifier: authorization.codeVerifier,
        redirectURI: authorization.redirectURI)
    } catch OAuthError.cancelled {
    } catch OAuthError.invalidCallback {
      notice = "GitHub 확인을 받지 못했어요. 다시 시도해 주세요"
    } catch SessionError.signedOut {
      return true
    } catch {
      notice = ProjectFailure.githubMessage(for: error, step: .connect)
      if ProjectFailure.isProviderDisabled(error) { connectDisabled = true }
    }
    return false
  }

  /// 세션이 끝났으면 true
  func grant(
    using web: WebAuthenticationSession, session: SessionStore, profile: MyProfileStore
  ) async -> Bool {
    guard let clientID = config.githubAppClientID, !isWorking else { return false }
    isWorking = true
    notice = nil
    defer { isWorking = false }
    let authorization = GitHubAuthorization.grant(clientID: clientID)
    do {
      let code = try await web.code(for: authorization)
      try await catalog.importGranted(
        code: code, codeVerifier: authorization.codeVerifier,
        redirectURI: authorization.redirectURI, using: session)
    } catch OAuthError.cancelled {
    } catch OAuthError.invalidCallback {
      notice = "GitHub 확인을 받지 못했어요. 다시 시도해 주세요"
    } catch SessionError.signedOut {
      return true
    } catch {
      notice = ProjectFailure.githubMessage(for: error, step: .grant)
      if ProjectFailure.isProviderDisabled(error) { grantDisabled = true }
      if ProjectFailure.isGitHubDisconnected(error) { await profile.load() }
    }
    return false
  }
}
