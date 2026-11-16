import Foundation
import Observation

/// 활동 한 건(`GET /v1/activities/{id}`, 토큰 없이). 화면마다 하나씩 만들어 쓴다
@Observable
final class ActivityDetailStore {
  enum Status: Equatable {
    case loading
    case loaded(Activity)
    /// 없는 활동(404)이거나 id 모양이 틀리다(400)
    case notFound
    case failed(String)
  }

  let id: String
  private(set) var status: Status = .loading
  @ObservationIgnored private var generation = 0

  init(id: String) {
    self.id = id
  }

  /// 다시 묻는다. 이미 보이는 활동은 다시 묻는 동안, 그리고 실패해도 그대로 둔다
  func load(using session: SessionStore) async {
    #if DEBUG
      // 가짜 상태: 발견 목록의 가짜 줄에서 같은 id의 활동을 상세 모양으로 읽는다
      if DebugFixtures.isOn {
        // `DEARBY_FIXTURE_TRACKS=capacity`: 첫 활동에 정원 · 가리기가 있는 구분을 넣는다
        var json = DebugFixtures.discoverLines
        if let groups = DebugFixtures.detailTrackGroups,
          let range = json.range(of: #""trackGroups": []"#)
        {
          json.replaceSubrange(range, with: #""trackGroups": "# + groups)
        }
        // `DEARBY_FIXTURE_JOIN=approval|instant`: 첫 활동을 앱 참여 활동으로
        if let join = DebugFixtures.value("JOIN"),
          let range = json.range(of: #""joinMode": "EXTERNAL""#)
        {
          json.replaceSubrange(range, with: #""joinMode": ""# + join.uppercased() + "\"")
        }
        let list = DebugFixtures.decode(json, as: FixtureActivities.self)
        status = list.items.first { $0.id == id }.map(Status.loaded) ?? .notFound
        return
      }
    #endif
    generation += 1
    let started = generation
    if case .loaded = status {} else { status = .loading }
    let id = id
    let result: Result<Activity, any Error> = await Task {
      do {
        return .success(
          try await session.sendPublic(
            APIRequest(method: .get, path: "/v1/activities/\(id)"), as: Activity.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation else { return }
    switch result {
    case .success(let activity):
      status = .loaded(activity)
    case .failure(let error):
      if LoadFailure.isNotFound(error) {
        status = .notFound
      } else if case .loaded = status {
        // 보이던 활동을 둔다
      } else {
        status = .failed(LoadFailure.message(for: error, subject: "활동"))
      }
    }
  }
}

#if DEBUG
  nonisolated private struct FixtureActivities: Decodable {
    let items: [Activity]
  }
#endif
