import Foundation
import Observation

/// 이 활동 · 시리즈를 관련 활동으로 고른 활동들(토큰 없이). 화면마다 하나씩 만들어 쓴다.
/// 서버에 없거나 받지 못하면 비어 있고 묶음을 그리지 않는다(관련 활동은 곁가지라 실패를 따로 알리지 않는다)
@Observable
final class RelatingActivitiesStore {
  private(set) var items: [RelatingActivity] = []
  @ObservationIgnored private let path: String

  /// 활동 상세: 그 활동을 고른 것과 그 활동의 시리즈를 고른 것을 함께 준다
  static func activity(_ id: String) -> RelatingActivitiesStore {
    RelatingActivitiesStore(path: "/v1/activities/\(id)/related-activities")
  }

  /// 프로그램(시리즈) 화면: 그 시리즈를 고른 것만
  static func program(_ id: String) -> RelatingActivitiesStore {
    RelatingActivitiesStore(path: "/v1/programs/\(id)/related-activities")
  }

  private init(path: String) {
    self.path = path
  }

  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        items =
          DebugFixtures.relatingActivities(path: path).map {
            DebugFixtures.decode($0, as: RelatingActivityList.self).items
          } ?? []
        return
      }
    #endif
    do {
      let list: RelatingActivityList = try await session.sendPublic(
        APIRequest(method: .get, path: path))
      items = list.items
    } catch {
      // 보이던 목록은 그대로 둔다
    }
  }
}
