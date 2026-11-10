import Foundation

/// 프로그램 화면으로 가는 값. `id`만 있으면 어디서든 열 수 있고, 활동 상세처럼 프로그램을 이미 가졌다면 같이 줘
/// 응답이 오기 전에 머리를 먼저 그린다(조직 줄 메뉴의 상위 조직 사슬까지 들어 있다)
nonisolated struct ProgramDestination: Hashable, Sendable {
  let id: String
  var summary: Program?

  init(id: String, summary: Program? = nil) {
    self.id = id
    self.summary = summary
  }

  init(_ program: Program) {
    self.init(id: program.id, summary: program)
  }
}
