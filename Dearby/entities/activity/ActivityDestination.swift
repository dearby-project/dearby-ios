import Foundation

/// 활동 상세로 가는 값. `id`만 있으면 어디서든 열 수 있고(딥 링크 · 프로그램 화면),
/// 목록에서 눌렀다면 이미 가진 요약(`summary`)을 같이 줘 상세 응답이 오기 전에 머리를 먼저 그린다.
nonisolated struct ActivityDestination: Hashable, Sendable {
  let id: String
  var summary: ActivitySummary?
  /// 홈 행처럼 줌 출발점이 있는 곳에서 열었다. 그 밖(프로그램 · 조직 화면, 딥 링크)은 기본 push다
  var zooms: Bool
  /// 열자마자 띄울 과제(과제 알림을 눌렀다)
  var assignmentID: String?

  init(
    id: String, summary: ActivitySummary? = nil, zooms: Bool = false, assignmentID: String? = nil
  ) {
    self.id = id
    self.summary = summary
    self.zooms = zooms
    self.assignmentID = assignmentID
  }

  init(_ summary: ActivitySummary, zooms: Bool = false) {
    self.init(id: summary.id, summary: summary, zooms: zooms)
  }
}
