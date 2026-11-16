import Foundation
import Observation

/// 발견의 이름 검색(서버 discover.md "검색"): 검색어 하나로 활동(`/v1/activities?q=`) · 시리즈(`/v1/programs?q=`) · 조직(`/v1/organizations?q=`)을
/// 토큰 없이 함께 부른다. 입력이 0.3초 멈춘 뒤에 부르고(부르는 쪽의 `task(id:)`가 앞의 검색을 취소한다) 묶음마다 첫 쪽 20개를 보인다.
/// 한 목록이 실패해도 받은 목록은 보이고, 셋 다 실패했을 때만 실패로 본다
@Observable
final class DiscoverSearchModel {
  enum Status: Equatable {
    case idle
    case searching
    case loaded
    case failed
  }

  private(set) var status: Status = .idle
  private(set) var activities: [ActivitySummary] = []
  private(set) var programs: [Program] = []
  private(set) var organizations: [OrganizationSummary] = []

  var isEmpty: Bool { activities.isEmpty && programs.isEmpty && organizations.isEmpty }

  func search(_ text: String, using session: SessionStore) async {
    let query = text.trimmingCharacters(in: .whitespacesAndNewlines).clamped(toScalars: 100)
    guard !query.isEmpty else {
      status = .idle
      (activities, programs, organizations) = ([], [], [])
      return
    }
    if status != .loaded { status = .searching }
    try? await Task.sleep(for: .milliseconds(300))
    if Task.isCancelled { return }
    #if DEBUG
      if DebugFixtures.isOn { return searchFixtures(query) }
    #endif
    let items = [URLQueryItem(name: "q", value: query), URLQueryItem(name: "size", value: "20")]
    async let foundActivities = try? session.sendPublic(
      APIRequest(method: .get, path: "/v1/activities", query: items), as: ActivityPage.self)
    async let foundPrograms = try? session.sendPublic(
      APIRequest(method: .get, path: "/v1/programs", query: items), as: ProgramSearchPage.self)
    async let foundOrganizations = try? session.sendPublic(
      APIRequest(method: .get, path: "/v1/organizations", query: items), as: OrganizationPage.self)
    let (first, second, third) = await (foundActivities, foundPrograms, foundOrganizations)
    if Task.isCancelled { return }
    activities = first?.items ?? []
    programs = second?.items ?? []
    organizations = third?.items ?? []
    status = first == nil && second == nil && third == nil ? .failed : .loaded
  }

  #if DEBUG
    /// 가짜 상태: 가짜 줄과 조직에서 이름에 그 글자가 든 것을 찾는다
    private func searchFixtures(_ query: String) {
      let lines = DebugFixtures.decode(DebugFixtures.discoverLines, as: DiscoverPage.self).items
      let found = lines.map(\.activity)
      activities = found.filter { $0.name.localizedCaseInsensitiveContains(query) }
      programs = found.map(\.program).filter { $0.name.localizedCaseInsensitiveContains(query) }
      organizations = DebugFixtures.decode(
        DebugFixtures.discoverOrganizations, as: DiscoverOrganizationList.self
      ).items.map(\.summary).filter { $0.name.localizedCaseInsensitiveContains(query) }
      status = .loaded
    }
  #endif
}
