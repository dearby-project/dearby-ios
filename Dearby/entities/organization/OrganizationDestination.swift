import Foundation

/// 조직 화면으로 가는 값. `id`만 있으면 어디서든 열 수 있고, 하위 조직 행에서 눌렀다면 가진 요약을 같이 줘
/// 응답이 오기 전에 이름과 로고를 먼저 그린다
nonisolated struct OrganizationDestination: Hashable, Sendable {
  let id: String
  var summary: OrganizationSummary?

  init(id: String, summary: OrganizationSummary? = nil) {
    self.id = id
    self.summary = summary
  }

  init(_ summary: OrganizationSummary) {
    self.init(id: summary.id, summary: summary)
  }
}
