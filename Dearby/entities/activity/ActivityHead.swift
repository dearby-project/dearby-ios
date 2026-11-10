import Foundation

/// 활동 상세 머리를 그리는 값. 목록 요약과 상세 응답이 같은 칸을 가져서 어느 쪽으로든 만든다
nonisolated struct ActivityHead: Hashable, Sendable {
  let program: Program
  let name: String
  let status: RecruitmentStatus
  let recruitment: ActivityRange
  let period: ActivityRange
  let place: ActivityPlace?

  init(_ summary: ActivitySummary) {
    program = summary.program
    name = summary.name
    status = summary.recruitmentStatus
    recruitment = summary.recruitment
    period = summary.period
    place = summary.place
  }

  init(_ activity: Activity) {
    program = activity.program
    name = activity.name
    status = activity.recruitmentStatus
    recruitment = activity.recruitment
    period = activity.period
    place = activity.place
  }
}
