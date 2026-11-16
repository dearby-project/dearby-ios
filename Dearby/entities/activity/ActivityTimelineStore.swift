import Foundation
import Observation

/// 활동 상세의 타임라인과 트랙 고르기(`GET /v1/activities/{id}/timeline?trackIds=`, 계약 "트랙을 골라야 일정이 보입니다").
/// 어느 트랙으로 받는지(웹 `use-timeline.ts`와 같다):
/// * 이 화면에서 고른 트랙이 있으면 그것(고르면 기기에 기억한다: UserDefaults `dearby-tracks-{활동 id}`)
/// * 로그인했으면 먼저 내 참가 기록의 구분으로(`trackIds`를 빼고) 받는다. 담지 않은 활동이면 기기에 기억한 트랙으로 다시 받는다
/// * 로그인하지 않았으면 기기에 기억한 트랙
/// 타임라인이 없는 서버(404)이거나 받지 못하면 `unavailable`이고 화면은 지금의 일정 묶음으로 되돌아간다
@Observable
final class ActivityTimelineStore {
  enum Status: Equatable {
    case loading
    case loaded(ActivityTimeline)
    case unavailable
  }

  let activityID: String
  private(set) var status: Status = .loading
  /// 이 화면에서 고른 트랙
  @ObservationIgnored private var picked: [String]?
  @ObservationIgnored private var generation = 0

  init(activityID: String) {
    self.activityID = activityID
  }

  var timeline: ActivityTimeline? {
    if case .loaded(let timeline) = status { return timeline }
    return nil
  }

  /// 다시 받는다. 보이던 타임라인은 다시 받는 동안과 실패해도 그대로 둔다
  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    let remembered = Self.remembered(activityID)
    let signedIn = session.userID != nil
    var result = await fetch(picked ?? (signedIn ? nil : remembered), using: session)
    // 로그인했지만 담지 않은 활동: 내 구분이 없으니 기기에 기억한 트랙으로 본다
    if signedIn, picked == nil, let remembered, case .success(let first) = result,
      first?.trackChoice.myTrackIds == nil
    {
      result = await fetch(remembered, using: session)
    }
    guard started == generation else { return }
    switch result {
    case .success(let timeline?): status = .loaded(timeline)
    case .success(nil): status = .unavailable
    case .failure: if timeline == nil { status = .unavailable }
    }
  }

  /// 트랙 고르기 시트에서 골랐다: 기기에 기억하고 그 트랙으로 다시 받는다
  func pick(_ trackIDs: [String], using session: SessionStore) async {
    UserDefaults.standard.set(trackIDs, forKey: Self.key(activityID))
    picked = trackIDs
    await load(using: session)
  }

  /// 404(타임라인이 없는 서버, 없는 활동)는 nil
  private func fetch(_ trackIDs: [String]?, using session: SessionStore) async -> Result<
    ActivityTimeline?, any Error
  > {
    #if DEBUG
      if DebugFixtures.isOn {
        let json = DebugFixtures.value("TIMELINE").flatMap {
          DebugFixtures.timeline($0, trackIds: trackIDs)
        }
        return .success(json.map { DebugFixtures.decode($0, as: ActivityTimeline.self) })
      }
    #endif
    let request = APIRequest(
      method: .get, path: "/v1/activities/\(activityID)/timeline",
      query: trackIDs.map { [URLQueryItem(name: "trackIds", value: $0.joined(separator: ","))] }
        ?? [])
    // 기다리는 화면과 따로 띄워 화면을 떠나도 끝까지 받는다. 토큰이 있으면 내 구분과 진행 상태가 붙는다
    return await Task {
      do {
        if session.userID != nil {
          do {
            return .success(try await session.send(request, as: ActivityTimeline.self))
          } catch SessionError.signedOut {
            // 그 사이 로그아웃했으면 방문자로 받는다
          }
        }
        return .success(try await session.sendPublic(request, as: ActivityTimeline.self))
      } catch let error as APIError where error.status == 404 {
        return .success(nil)
      } catch {
        return .failure(error)
      }
    }.value
  }

  private static func key(_ activityID: String) -> String { "dearby-tracks-\(activityID)" }

  private static func remembered(_ activityID: String) -> [String]? {
    UserDefaults.standard.stringArray(forKey: key(activityID))
  }
}
