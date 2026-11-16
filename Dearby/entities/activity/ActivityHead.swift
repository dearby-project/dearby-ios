import Foundation

/// 활동 상세 머리를 그리는 값. 목록 요약과 상세 응답이 같은 칸을 가져서 어느 쪽으로든 만든다
nonisolated struct ActivityHead: Hashable, Sendable {
  let program: Program
  let name: String
  let status: RecruitmentStatus
  let recruitment: ActivityRange
  let period: ActivityRange
  let place: ActivityPlace?
  /// 장소 · 활동 기간의 남은 묶음 이름. 있으면 값 대신 `〈묶음〉을 선택하면 볼 수 있어요`를 보인다
  let placePending: [String]
  let periodPending: [String]
  /// 구분 고르기 메뉴의 묶음과 항목(요약과 상세가 같은 모양이 되게 요약의 꼴로 둔다)
  let trackGroups: [ActivityTrackGroup<ActivityTrackSummary>]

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
    trackGroups = summary.trackGroups
  }

  /// 장소 · 활동 기간은 고른 항목(`chosen`)으로 해석한 값이다
  init(_ activity: Activity, chosen: Set<String>) {
    let resolved = activity.resolved(chosen)
    program = activity.program
    name = activity.name
    status = activity.recruitmentStatus
    recruitment = activity.recruitment
    period = resolved.period
    place = resolved.place
    placePending = ActivityChoices.groupsChanging(activity, .place, chosen: chosen)
    periodPending = ActivityChoices.groupsChanging(activity, .period, chosen: chosen)
    trackGroups = activity.trackGroups.map { group in
      ActivityTrackGroup(
        id: group.id, label: group.label, name: group.name, icon: group.icon,
        tracks: group.tracks.map {
          ActivityTrackSummary(
            id: $0.id, name: $0.name, place: $0.overrides.place, full: $0.full)
        }, hideOtherTracks: group.hideOtherTracks)
    }
  }
}
