import Foundation
import Observation

/// 저장소 고르기에 보이는 GitHub 저장소 목록: 연결한 계정의 공개 저장소(쪽마다 100개, 이어 받기)와,
/// GitHub App에서 가져온 비공개 · 조직 저장소(맨 위, 한 번에 모두). 같은 이름은 한 번만 보인다
@Observable
final class GitHubRepositoryCatalog {
  /// 검색하는 동안 남은 쪽을 이어 받는 상한(첫 쪽 포함 5쪽 = 500개). 목록 · 가져오기는 사용자마다 10분에 30번이다
  static let searchPageLimit = 5

  private(set) var publicItems: [GitHubRepositorySummary] = []
  private(set) var nextPage: Int?
  private(set) var pagesLoaded = 0
  /// 첫 쪽을 기다리는 중
  private(set) var isLoadingFirst = false
  private(set) var isLoadingMore = false
  /// 첫 쪽을 받지 못했다(목록이 비어 있을 때만 보인다)
  private(set) var firstError: Error?
  /// 다음 쪽을 받지 못했다(이미 받은 목록은 그대로 둔다)
  private(set) var moreError: Error?

  private(set) var granted: [GitHubRepositorySummary]?
  private(set) var grantedTruncated = false

  /// 합친 목록: 가져온 것 → 공개 목록, 이름이 같으면(대소문자 무시) 앞의 것만
  var items: [GitHubRepositorySummary] {
    var seen = Set<String>()
    return ((granted ?? []) + publicItems).filter { seen.insert($0.fullName.lowercased()).inserted }
  }

  var hasNextPage: Bool { nextPage != nil }
  var isLoaded: Bool { pagesLoaded > 0 }

  /// 공개 목록의 첫 쪽. 이미 받았으면 다시 받지 않는다(호출 횟수 제한이 있다)
  func loadFirst(using session: SessionStore) async {
    guard !isLoaded, !isLoadingFirst else { return }
    isLoadingFirst = true
    firstError = nil
    defer { isLoadingFirst = false }
    do {
      let page = try await ProjectLookups.publicRepositories(page: 1, using: session)
      publicItems = page.items
      nextPage = page.nextPage
      pagesLoaded = 1
    } catch is CancellationError {
    } catch {
      firstError = error
    }
  }

  func loadNextPage(using session: SessionStore) async {
    guard let page = nextPage, !isLoadingMore, !isLoadingFirst else { return }
    isLoadingMore = true
    moreError = nil
    defer { isLoadingMore = false }
    do {
      let next = try await ProjectLookups.publicRepositories(page: page, using: session)
      publicItems += next.items
      nextPage = next.nextPage
      pagesLoaded += 1
    } catch is CancellationError {
    } catch {
      moreError = error
    }
  }

  /// 첫 쪽 오류를 지우고 다시 받을 수 있게 한다
  func retryFirst(using session: SessionStore) async {
    firstError = nil
    await loadFirst(using: session)
  }

  /// GitHub App에서 가져온 저장소로 바꾼다. 실패하면 던진다(앞서 가져온 것은 그대로)
  func importGranted(
    code: String, codeVerifier: String?, redirectURI: String, using session: SessionStore
  ) async throws {
    let page = try await ProjectLookups.grantedRepositories(
      code: code, codeVerifier: codeVerifier, redirectURI: redirectURI, using: session)
    granted = page.items
    grantedTruncated = page.truncated
  }
}
