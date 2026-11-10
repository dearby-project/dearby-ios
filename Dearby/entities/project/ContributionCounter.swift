import Foundation
import Observation

/// 폼에서 센 GitHub 기여 수(서버 profile.md "GitHub 기여 수"). 저장소를 넣을 때와 다시 세기를 누를 때만 부른다(사용자마다 10분에 5번).
/// 서버가 센 숫자를 기록해 두었다가 프로젝트를 저장할 때 저장소에 붙이므로, 결과는 화면에만 쓰고 저장 본문에는 넣지 않는다.
/// 연달아 넣은 저장소는 `delay` 동안 모아 한 번에 센다(저장소를 하나씩 넣어도 횟수 제한에 걸리지 않게).
/// 실패해도 저장은 막지 않는다. 저장하기 전에 `settled()`로 세는 중인 요청을 기다리면 숫자가 저장에 붙는다
@Observable
final class ContributionCounter {
  /// 소문자 이름 → 센 결과
  private(set) var results: [String: ContributionCount] = [:]
  /// 모으는 중이거나 세는 중인 소문자 이름
  private(set) var pending: Set<String> = []
  /// 마지막 세기가 실패했다(저장은 막지 않는다)
  private(set) var failure: Error?

  @ObservationIgnored private let session: SessionStore
  @ObservationIgnored private let delay: Duration
  @ObservationIgnored private var queue: [String] = []
  @ObservationIgnored private var collecting: Task<Void, Never>?
  @ObservationIgnored private var running: Task<Void, Never>?

  init(session: SessionStore, delay: Duration = .seconds(1)) {
    self.session = session
    self.delay = delay
  }

  private static func key(_ fullName: String) -> String { fullName.lowercased() }

  /// 저장소를 넣을 때: 이 폼에서 아직 세지 않았고 세는 중도 아닌 이름만
  func count(_ fullNames: [String]) {
    for name in fullNames where results[Self.key(name)] == nil && !pending.contains(Self.key(name))
    {
      queue.append(name)
      pending.insert(Self.key(name))
    }
    guard !queue.isEmpty, running == nil else { return }
    collecting?.cancel()
    collecting = Task { [delay] in
      try? await Task.sleep(for: delay)
      if !Task.isCancelled { flush() }
    }
  }

  /// 얻지 못한 칸이 있어 다시 세기로 센다(결과는 있어도 다시 부른다)
  func recount(_ fullNames: [String]) {
    for name in fullNames { results[Self.key(name)] = nil }
    count(fullNames)
  }

  private func flush() {
    collecting?.cancel()
    collecting = nil
    guard running == nil, !queue.isEmpty else { return }
    let batch = Array(queue.prefix(10))
    queue.removeFirst(batch.count)
    failure = nil
    running = Task {
      do {
        let items = try await ProjectLookups.contributions(of: batch, using: session)
        for item in items { results[Self.key(item.fullName)] = item }
      } catch is CancellationError {
      } catch {
        failure = error
      }
      for name in batch { pending.remove(Self.key(name)) }
      running = nil
      // 세는 사이 더 넣은 저장소가 있으면 이어서 한 번 더 센다(실패했으면 이어 부르지 않는다)
      if failure == nil { flush() } else { dropQueue() }
    }
  }

  private func dropQueue() {
    for name in queue { pending.remove(Self.key(name)) }
    queue = []
  }

  /// 모으는 중인 것은 바로 보내고, 세는 요청이 모두 끝나기를 기다린다(실패도 끝난 것)
  func settled() async {
    flush()
    while let task = running { await task.value }
  }

  /// `settled()`와 같지만 `limit`까지만 기다린다. 넘으면 그냥 돌아온다(센 숫자는 서버가 7일 기록하므로 다음 저장에 붙는다)
  func settled(upTo limit: Duration) async {
    flush()
    let deadline = ContinuousClock.now.advanced(by: limit)
    while running != nil, ContinuousClock.now < deadline {
      try? await Task.sleep(for: .milliseconds(100))
    }
  }

  /// 시트가 닫힐 때: 아직 보내지 않은 것은 버리고 가는 중인 요청은 취소한다
  func cancel() {
    collecting?.cancel()
    collecting = nil
    running?.cancel()
    dropQueue()
  }

  // MARK: 화면이 읽는 값

  func isCounting(_ fullName: String) -> Bool { pending.contains(Self.key(fullName)) }

  /// 이 폼에서 세었다(성공 · 볼 수 없음 모두)
  func isCounted(_ fullName: String) -> Bool { results[Self.key(fullName)] != nil }

  /// 볼 수 없어 가져오기부터 다시 해야 한다
  func importRequired(_ fullName: String) -> Bool {
    results[Self.key(fullName)]?.importRequired == true
  }

  /// 이 폼에서 센 숫자가 하나라도 있다(저장해야 붙으므로 바꾼 것으로 친다)
  func hasNew(in fullNames: [String]) -> Bool {
    fullNames.contains { results[Self.key($0)]?.hasAnyCount == true }
  }

  /// 저장소 줄에 그릴 값: 새로 센 칸이 있으면 그 숫자, 얻지 못한 칸은 저장된 숫자(서버도 null로 덮지 않는다).
  /// 방금 센 숫자에는 기준 날짜를 붙이지 않는다(저장하면 서버가 센 시각을 준다)
  func shown(_ repository: GitHubRepository) -> GitHubRepository {
    guard let fresh = results[Self.key(repository.fullName)] else { return repository }
    return GitHubRepository(
      fullName: repository.fullName, repositoryRole: repository.repositoryRole,
      verified: repository.verified,
      commitCount: fresh.commitCount ?? repository.commitCount,
      issueCount: fresh.issueCount ?? repository.issueCount,
      pullRequestCount: fresh.pullRequestCount ?? repository.pullRequestCount,
      countedAt: fresh.hasAnyCount ? nil : repository.countedAt)
  }

  /// 얻지 못한 칸이 있다(다시 세기 대상)
  func isMissing(_ repository: GitHubRepository) -> Bool {
    let shown = shown(repository)
    return shown.commitCount == nil || shown.issueCount == nil || shown.pullRequestCount == nil
  }
}
