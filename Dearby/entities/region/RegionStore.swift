import Foundation
import Observation

/// 지역 칩(`GET /v1/regions`, 토큰 없이): 활동이 있는 시 · 도를 많은 순으로 둔다. 못 받으면 비워 둔다(칩만 빠지고 "내 주변" · "온라인"은 남는다)
@Observable
final class RegionStore {
  private(set) var provinces: [Region] = []
  private(set) var isLoaded = false

  func loadIfNeeded(using session: SessionStore) async {
    guard !isLoaded else { return }
    await load(using: session)
  }

  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        provinces = Self.sorted(
          DebugFixtures.decode(DebugFixtures.regions, as: RegionList.self).items)
        isLoaded = true
        return
      }
    #endif
    let request = APIRequest(method: .get, path: "/v1/regions")
    if let list = try? await session.sendPublic(request, as: RegionList.self) {
      provinces = Self.sorted(list.items)
      isLoaded = true
    }
  }

  func region(code: String) -> Region? { provinces.first { $0.code == code } }

  /// 목록에 나올 줄이 하나도 없는 시 · 도는 뺀다. 같은 수면 서버 순서를 지킨다(안정 정렬)
  private static func sorted(_ items: [Region]) -> [Region] {
    items.enumerated()
      .filter { $0.element.programCount > 0 }
      .sorted {
        $0.element.programCount != $1.element.programCount
          ? $0.element.programCount > $1.element.programCount : $0.offset < $1.offset
      }
      .map(\.element)
  }
}
