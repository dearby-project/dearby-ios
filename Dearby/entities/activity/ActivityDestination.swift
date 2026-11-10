import Foundation

/// 활동 상세로 가는 값. `id`만 있으면 어디서든 열 수 있고(딥 링크 · 프로그램 화면),
/// 목록에서 눌렀다면 이미 가진 요약(`summary`)을 같이 줘 상세 응답이 오기 전에 머리를 먼저 그린다.
/// 같은 활동이면 같은 값이다(요약이 달라도 `id`만 견준다)
nonisolated struct ActivityDestination: Hashable, Sendable {
  let id: String
  var summary: ActivitySummary?

  init(id: String, summary: ActivitySummary? = nil) {
    self.id = id
    self.summary = summary
  }

  init(_ summary: ActivitySummary) {
    self.init(id: summary.id, summary: summary)
  }

  static func == (lhs: ActivityDestination, rhs: ActivityDestination) -> Bool {
    lhs.id == rhs.id
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine(id)
  }
}
