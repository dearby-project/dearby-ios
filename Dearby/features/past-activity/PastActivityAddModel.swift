import Foundation
import Observation

/// 지난 활동 추가 화면의 검색 · "참여했어요" 흐름(서버 participation.md "지난 활동 추가", 계약 05 "지난 활동 추가"의 1단계).
/// 검색은 끝난 활동 · 지난 기수까지 찾는다(`GET /v1/activities?q=&includeEnded=true&recruitmentStatus=CLOSED`, 토큰 없이).
/// 검색어가 멈춘 뒤 약 300ms에 첫 쪽(스무 건)을 묻고, 꽉 찬 쪽 뒤에만 다음 쪽을 받는다.
/// "참여했어요"는 `PUT /v1/my-activities/{id}/attendance`다: 수집한 활동은 참가 확정 + 본인 수료, 호스트가 연 활동은 호스트에게 참여 확인 요청
@Observable
final class PastActivityAddModel {
  enum Status: Equatable {
    /// 검색어가 비어 묻지 않았다
    case idle
    case searching
    case loaded
    case failed
  }

  /// 결과 줄 하나가 내 기록으로 어떤 상태인가
  enum Attendance: Equatable {
    /// 아직 누르지 않았다
    case available
    /// 수집한 활동에 "참여했어요"를 눌렀다(본인 기록)
    case attended(completed: Bool)
    /// 호스트가 연 활동에 낸 참여 확인 요청이 확인을 기다린다
    case awaiting
    /// 호스트가 요청을 확인했다
    case confirmed(completed: Bool)
    /// 호스트가 요청을 거절했다
    case rejected
    /// 참여 신청이 따로 있다(앱 안 신청 · 대기 · 거절). 이 화면에서는 건드리지 않는다
    case applied
  }

  static let pageSize = 20

  var query = ""
  private(set) var status: Status = .idle
  private(set) var results: [ActivitySummary] = []
  private(set) var hasMore = false
  /// 처리 중인 활동 id(버튼을 한 번만 누르게 한다)
  private(set) var busy: Set<String> = []
  private(set) var requests: [PastActivityRequest] = []
  @ObservationIgnored private var page = 0
  @ObservationIgnored private var generation = 0
  @ObservationIgnored private var isLoadingMore = false

  init() {
    #if DEBUG
      query = DebugFixtures.value("PASTQUERY") ?? ""
    #endif
  }

  var trimmedQuery: String {
    query.trimmingCharacters(in: .whitespacesAndNewlines).clamped(toScalars: 100)
  }

  // MARK: 검색

  /// 검색어가 바뀐 뒤 부른다(`.task(id:)`). 입력이 멈출 때까지 기다리다 바뀌면 이 작업은 취소된다
  func search(using session: SessionStore) async {
    generation += 1
    let started = generation
    guard !trimmedQuery.isEmpty else {
      results = []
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

  /// 목록 끝이 보이면 다음 쪽을 받는다(한 번에 한 쪽)
  func loadMore(using session: SessionStore) async {
    guard hasMore, !isLoadingMore, status == .loaded else { return }
    isLoadingMore = true
    defer { isLoadingMore = false }
    await fetch(page: page + 1, replacing: false, started: generation, using: session)
  }

  private func fetch(page next: Int, replacing: Bool, started: Int, using session: SessionStore)
    async
  {
    #if DEBUG
      if DebugFixtures.isOn {
        results = DebugPastActivityFixtures.search(trimmedQuery)
        hasMore = false
        status = .loaded
        return
      }
    #endif
    let request = APIRequest(
      method: .get, path: "/v1/activities",
      query: [
        URLQueryItem(name: "q", value: trimmedQuery),
        URLQueryItem(name: "includeEnded", value: "true"),
        URLQueryItem(name: "recruitmentStatus", value: RecruitmentStatus.closed.rawValue),
        URLQueryItem(name: "page", value: String(next)),
        URLQueryItem(name: "size", value: String(Self.pageSize)),
      ])
    // 기다리는 화면이 취소돼도 요청은 끝까지 간다
    let result: Result<ActivityPage, any Error> = await Task {
      do {
        return .success(try await session.sendPublic(request, as: ActivityPage.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation else { return }
    switch result {
    case .success(let result):
      let known = Set(results.map(\.id))
      results = replacing ? result.items : results + result.items.filter { !known.contains($0.id) }
      page = next
      hasMore = result.items.count >= Self.pageSize
      status = .loaded
    case .failure:
      // 첫 쪽이 실패하면 이전 검색어의 결과를 새 검색어 아래에 남기지 않는다. 다음 쪽 실패는 받은 목록을 그대로 둔다
      if replacing {
        results = []
        hasMore = false
        status = .failed
      }
    }
  }

  // MARK: 내 기록

  /// 내 활동 가운데 이 활동의 기록으로 줄의 상태를 정한다
  static func attendance(of record: MyActivity?) -> Attendance {
    guard let record else { return .available }
    if record.confirmationRequest {
      switch record.approvalStatus {
      case .pending: return .awaiting
      case .approved: return .confirmed(completed: record.completion != nil)
      case .rejected: return .rejected
      case .unknown, nil: return .available
      }
    }
    if record.approvalStatus != nil { return .applied }
    if record.attendedAt != nil { return .attended(completed: record.completion != nil) }
    return .available
  }

  /// "참여했어요". 성공하면 서버가 돌려준 내 활동을 `store`에 넣는다. 실패하면 알림 글을 돌려준다
  func attend(
    _ activity: ActivitySummary, completed: Bool, store: MyActivitiesStore,
    using session: SessionStore
  ) async -> String? {
    guard busy.insert(activity.id).inserted else { return nil }
    defer { busy.remove(activity.id) }
    #if DEBUG
      if DebugFixtures.isOn {
        store.upsert(DebugPastActivityFixtures.attended(activity, completed: completed))
        return nil
      }
    #endif
    do {
      let mine: MyActivity = try await session.send(
        APIRequest(
          method: .put, path: "/v1/my-activities/\(activity.id)/attendance",
          body: AttendanceBody(completed: completed)))
      store.upsert(mine)
      return nil
    } catch SessionError.signedOut {
      return "로그인이 필요해요"
    } catch {
      return PastActivityFailure.attendanceMessage(for: error)
    }
  }

  /// 거두기: 수집한 활동은 참가 확정과 본인 수료를 지우고(`DELETE …/attendance`, 지원함은 남는다),
  /// 호스트에게 낸 요청은 내 활동에서 뺀다(`DELETE /v1/my-activities/{id}`)
  func withdraw(
    _ activity: ActivitySummary, record: MyActivity, store: MyActivitiesStore,
    using session: SessionStore
  ) async -> String? {
    guard busy.insert(activity.id).inserted else { return nil }
    defer { busy.remove(activity.id) }
    #if DEBUG
      if DebugFixtures.isOn {
        store.remove(activityID: activity.id)
        return nil
      }
    #endif
    do {
      if record.confirmationRequest {
        try await session.send(
          APIRequest(method: .delete, path: "/v1/my-activities/\(activity.id)"))
        store.remove(activityID: activity.id)
      } else {
        let mine: MyActivity = try await session.send(
          APIRequest(method: .delete, path: "/v1/my-activities/\(activity.id)/attendance"))
        store.upsert(mine)
      }
      return nil
    } catch SessionError.signedOut {
      return "로그인이 필요해요"
    } catch {
      return PastActivityFailure.attendanceMessage(for: error)
    }
  }

  // MARK: 내 등록 요청

  /// `GET /v1/past-activity-requests/me`: 대기 · 이어짐 · 반려를 보이는 목록. 실패하면 있던 목록을 그대로 둔다
  func loadRequests(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        requests = DebugPastActivityFixtures.requests()
        return
      }
    #endif
    guard
      let list = try? await session.send(
        APIRequest(method: .get, path: "/v1/past-activity-requests/me"),
        as: PastActivityRequestList.self)
    else { return }
    requests = list.items
  }

  private nonisolated struct AttendanceBody: Encodable, Sendable {
    let completed: Bool
  }
}
