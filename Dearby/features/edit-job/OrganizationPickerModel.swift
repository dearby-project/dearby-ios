import Foundation
import Observation

/// 조직 고르기의 검색 · 쪽 넘기기 · 고른 값. 검색어가 멈춘 뒤 약 300ms에 첫 쪽을 묻고, 꽉 찬 쪽 뒤에만 다음 쪽을 받는다.
/// 목록에 없는 조직은 검색어를 이름으로 넣을 수 있다(같은 이름의 조직이 결과에 있으면 고르게 하고 이 줄은 숨긴다)
@Observable
final class OrganizationPickerModel {
  enum Status {
    /// 검색어가 비어 묻지 않았다
    case idle
    case searching
    case loaded
    case failed(String)
  }

  var query = ""
  private(set) var items: [OrganizationSummary] = []
  private(set) var status: Status = .idle
  private(set) var hasMore = false
  private(set) var selection: CurrentJobDraft.Organization?
  @ObservationIgnored private var page = 0
  @ObservationIgnored private var generation = 0

  init(current: CurrentJobDraft.Organization?) {
    selection = current
  }

  var trimmedQuery: String {
    query.trimmingCharacters(in: .whitespacesAndNewlines).clamped(
      toScalars: OrganizationSearch.maxQueryLength)
  }

  /// 첫 쪽이 온 뒤에, 같은 이름의 결과가 없을 때만 "이름으로 넣기" 줄을 보인다
  var offersNamedRow: Bool {
    guard case .loaded = status, !trimmedQuery.isEmpty else { return false }
    let wanted = Self.normalized(trimmedQuery)
    return !items.contains { Self.normalized($0.name) == wanted }
  }

  var namedChoice: CurrentJobDraft.Organization { .named(trimmedQuery) }

  func isSelected(_ item: OrganizationSummary) -> Bool {
    if case .listed(let id, _, _) = selection { id == item.id } else { false }
  }

  var isNamedSelected: Bool {
    if case .named(let name) = selection { name == trimmedQuery } else { false }
  }

  func select(_ item: OrganizationSummary) {
    selection = .listed(id: item.id, name: item.name, ancestors: item.ancestorNames)
  }

  func selectNamed() {
    selection = namedChoice
  }

  /// 검색어가 바뀐 뒤 부른다(`.task(id:)`). 입력이 멈출 때까지 기다리다 바뀌면 이 작업은 취소된다
  func search(using session: SessionStore) async {
    generation += 1
    let started = generation
    guard !trimmedQuery.isEmpty else {
      items = []
      hasMore = false
      status = .idle
      return
    }
    status = .searching
    do {
      try await Task.sleep(for: .milliseconds(300))
    } catch {
      return
    }
    page = 0
    await fetch(page: 0, replacing: true, started: started, using: session)
  }

  /// 마지막 줄이 보이면 다음 쪽을 받는다
  func loadMoreIfNeeded(after item: OrganizationSummary, using session: SessionStore) async {
    guard hasMore, item.id == items.last?.id, case .loaded = status else { return }
    let started = generation
    await fetch(page: page + 1, replacing: false, started: started, using: session)
  }

  private func fetch(page next: Int, replacing: Bool, started: Int, using session: SessionStore)
    async
  {
    guard let request = OrganizationSearch.request(trimmedQuery, page: next) else { return }
    let result: Result<OrganizationSearchPage, any Error> = await Task {
      do {
        return .success(try await session.sendPublic(request, as: OrganizationSearchPage.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation else { return }
    switch result {
    case .success(let result):
      let known = Set(items.map(\.id))
      items = replacing ? result.items : items + result.items.filter { !known.contains($0.id) }
      page = next
      hasMore = result.items.count == OrganizationSearch.pageSize
      status = .loaded
    case .failure(let error):
      if replacing { status = .failed(LoadFailure.message(for: error, subject: "조직 목록")) }
    }
  }

  /// 대소문자와 한글 조합 방식을 가리지 않는 비교용 글
  private static func normalized(_ text: String) -> String {
    text.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
      .lowercased()
  }
}
