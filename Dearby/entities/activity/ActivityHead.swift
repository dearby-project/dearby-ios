import Foundation

/// 활동 상세 머리를 그리는 값. 목록 요약과 상세 응답이 같은 칸을 가져서 어느 쪽으로든 만든다
nonisolated struct ActivityHead: Hashable, Sendable {
  let program: Program
  let name: String
  let status: RecruitmentStatus
  let recruitment: ActivityRange
  let period: ActivityRange
  let place: ActivityPlace?
  /// 장소 · 활동 기간을 덮어쓰는 항목이 있는 묶음의 이름. 있으면 값 대신 `〈묶음〉을 선택하면 볼 수 있어요`를 보인다
  let placePending: [String]
  let periodPending: [String]

  init(_ summary: ActivitySummary) {
    program = summary.program
    name = summary.name
    status = summary.recruitmentStatus
    recruitment = summary.recruitment
    // 목록 요약에는 항목의 활동 기간 덮어쓰기가 없다. 구분이 있으면 상세가 올 때까지 활동 기간 줄을 그리지 않는다
    period = summary.trackGroups.isEmpty ? summary.period : .empty
    place = summary.place
    placePending = ActivityChoices.groupsChangingPlace(summary)
    periodPending = []
  }

  init(_ activity: Activity) {
    program = activity.program
    name = activity.name
    status = activity.recruitmentStatus
    recruitment = activity.recruitment
    period = activity.period
    place = activity.place
    placePending = ActivityChoices.groupsChanging(activity, .place)
    periodPending = ActivityChoices.groupsChanging(activity, .period)
  }
}
