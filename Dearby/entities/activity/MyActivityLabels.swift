import DearbyCore
import Foundation

/// 내 활동 행의 글(시안 ① "행은 하나", "내 활동 행은 고른 구분으로 해석"). 모두 서울 달력 기준이다
nonisolated enum MyActivityLabels {
  // MARK: 상태 글리프 줄

  /// 썸네일 아래 한 줄: 모양 + 이름. 찜 · 끝남은 회색, 선발 중은 호박색, 대기 중 · 참여 중은 청록으로 그린다
  struct Glyph: Hashable, Sendable {
    enum Kind: Sendable {
      case bookmarked, selecting, awaitingConfirmation, waiting, participating, ended
    }

    let kind: Kind
    let title: String
  }

  /// 서버 `status`로 정한다. 모르는 값이면 nil(글리프 줄을 그리지 않는다). 홈 묶음은 참여 중 · 대기 중 · 선발 중만 받아
  /// 찜 · 끝남 · 거절됨은 참여 이력(#21)에서 보인다.
  /// 선발 중의 이름은 모집이 열려 있으면 `지원`, 아니면 남은 첫 단계의 제목이다(서버 "지원 단계는 일정이 아니라 화면이
  /// `activity.recruitment`로 그린다"). 단계 이름이 없으면 `선발 중`. 앱 참여 활동은 `approvalStatus`로 `승인 대기` · `거절됨`을 쓴다
  static func glyph(_ item: MyActivity) -> Glyph? {
    switch item.status {
    case .participating: Glyph(kind: .participating, title: "참여 중")
    case .waiting: Glyph(kind: .waiting, title: "대기 중")
    case .selecting:
      Glyph(kind: .selecting, title: selectingTitle(item))
    // 호스트가 열어 둔 활동에 낸 "참여했어요" 요청: 선발 과정에 서지 않는다(서버 `AWAITING_CONFIRMATION`)
    case .awaitingConfirmation: Glyph(kind: .awaitingConfirmation, title: "확인 대기")
    case .bookmarked: Glyph(kind: .bookmarked, title: "찜")
    case .ended: Glyph(kind: .ended, title: item.approvalStatus == .rejected ? "거절됨" : "끝남")
    case .unknown, nil: nil
    }
  }

  /// 개인 기록(서버가 기간으로 정한 `PARTICIPATING` · `WAITING` · `ENDED`)의 글리프
  static func glyph(_ record: PersonalRecord) -> Glyph? {
    switch record.status {
    case .participating: Glyph(kind: .participating, title: "참여 중")
    case .waiting: Glyph(kind: .waiting, title: "대기 중")
    case .ended: Glyph(kind: .ended, title: "끝남")
    default: nil
    }
  }

  private static func selectingTitle(_ item: MyActivity) -> String {
    if item.approvalStatus == .pending { return "승인 대기" }
    // 첫 선발 단계가 시작하기 전(모집 마감 전)은 일정이 아니라 `지원` 단계다
    if [.open, .upcoming].contains(item.activity.recruitmentStatus) { return "지원" }
    let stage = item.resolved.schedules.first { $0.id == item.currentStageId }
    return ActivityLabels.nonEmpty(stage?.title) ?? "선발 중"
  }

  // MARK: 다음 일정 줄

  /// 달력 줄: 청록 값(`D-5`, `오늘`, `12월 23일 (수)`, `4시간 19분 후`, `진행 중`) + 굵은 라벨(`마감`, `행사`, `교육 시작`, `종료`)을 `D-5 · 마감` 순서로(DayCount)
  struct NextLine: Hashable, Sendable {
    let label: String
    let value: String
    /// 화면 읽기: `D-5` 대신 `5일 후`
    let spokenValue: String
  }

  /// 서버 `next`로 만든다. 끝난 활동 · 다음 일정이 없는 활동은 서버가 null을 주므로 줄이 없다.
  /// 24시간 넘게 남으면 서울 달력의 일수 차, 이하는 시간 · 분, 이미 시작했으면 `진행 중`이다.
  /// 시각이 없는 마감 · 끝은 23:59, 시작 · 일정은 00:00으로 본다(날짜만 있는 일정은 서버가 다음 일정으로 주는 동안 진행 중)
  static func nextLine(_ item: MyActivity, now: Date = .now) -> NextLine? {
    guard let next = item.next, let label = nextLabel(next, in: item) else { return nil }
    let isEnd = next.type == .recruitmentEnd || next.type == .periodEnd
    let time = next.at.time ?? (isEnd ? .endOfDay : .startOfDay)
    let target = Int64(next.at.day.date(at: time).timeIntervalSince1970)
    // 남은 시간 글자는 공용 코어가 만든다(`D-5` · `4시간 19분 후` · `35분 후` · `0분 후`). 그 분이 지났으면 nil이다
    guard let value = countdownText(now: Int64(now.timeIntervalSince1970), target: target) else {
      // 시작한 일정만 진행 중이다. 지난 마감 · 시작은 늦은 응답이 아니면 오지 않으니 줄을 뺀다
      if next.type == .schedule {
        return NextLine(label: label, value: "진행 중", spokenValue: "진행 중")
      }
      return nil
    }
    // 화면 읽기: `D-5` 대신 `5일 후`
    return NextLine(
      label: label, value: DayCount.limited(value), spokenValue: DayCount.spoken(value, what: nil))
  }

  private static func nextLabel(_ next: MyNextMoment, in item: MyActivity) -> String? {
    switch next.type {
    case .recruitmentStart: "모집 시작"
    case .recruitmentEnd: "마감"
    case .schedule:
      // 일정을 해석된 목록에서 못 찾으면 줄을 뺀다(대신 쓸 글이 없다)
      ActivityLabels.nonEmpty(item.resolved.schedules.first { $0.id == next.scheduleId }?.title)
    case .periodStart: "활동 시작"
    case .periodEnd: "종료"
    case .unknown: nil
    }
  }

  // MARK: 장소 · 구분 줄

  /// 행에서 아직 고르지 않은 구분 묶음. 고른 묶음의 값은 해석된 값에 이미 들어 있어 줄에 따로 쓰지 않는다
  private static func unchosenGroups(_ item: MyActivity) -> [ActivityTrackGroup<
    ActivityTrackSummary
  >] {
    let chosen = Set(item.trackIds)
    return item.activity.trackGroups.filter { group in
      !group.tracks.isEmpty && !group.tracks.contains { chosen.contains($0.id) }
    }
  }

  /// 장소 줄: 남은 묶음이 있으면 `캠퍼스별로 달라요`(여럿이면 `캠퍼스·트랙별로 달라요`), 없으면 해석된 장소의 짧은 꼴(없으면 이름, 주소).
  /// 남은 묶음은 서버 activity.md "표시 규칙"과 같다: 장소를 덮어쓰는 항목이 있는 묶음 가운데 아직 고르지 않았고,
  /// 묶음 순서상 뒤에 장소를 덮어쓴 항목을 고른 묶음이 없는 것(뒤에서 이미 덮어썼으면 앞 묶음을 무엇으로 골라도 값이 같다)
  static func placeLine(_ item: MyActivity) -> String? {
    let chosen = Set(item.trackIds)
    var laterOverrode = false
    var remaining: [String] = []
    for group in item.activity.trackGroups.reversed() {
      guard group.tracks.contains(where: { $0.place != nil }) else { continue }
      if !laterOverrode && !group.tracks.contains(where: { chosen.contains($0.id) }) {
        remaining.insert(group.name, at: 0)
      }
      if group.tracks.contains(where: { chosen.contains($0.id) && $0.place != nil }) {
        laterOverrode = true
      }
    }
    if !remaining.isEmpty { return remaining.joined(separator: "·") + "별로 달라요" }
    return ActivityLabels.placeLine(item.resolved.place)
  }

  /// 구분 줄: 아직 고르지 않은 묶음마다 한 줄(다 골랐으면 없다)
  static func trackLines(_ item: MyActivity) -> [ActivityLabels.TrackLine] {
    unchosenGroups(item).map { group in
      ActivityLabels.TrackLine(
        id: group.id, symbol: ActivityLabels.trackSymbol(group.icon), name: group.name,
        values: group.tracks.map(\.name).joined(separator: " · "))
    }
  }

  // MARK: 끝난 활동 줄

  /// 끝난 활동의 달력 줄(회색): 활동 기간이 끝났으면 `활동 종료 2025년 8월 30일 (토)`(시안 ⑧-0, 올해가 아니면 연도),
  /// 탈락으로 남겼으면 탈락한 단계 제목 + `탈락`(시안 ㉖-d2 `서류 발표 탈락`). 끝난 활동이 아니거나 쓸 날짜 · 단계가 없으면 nil
  static func endedLine(_ item: MyActivity, today: CalendarDay) -> (label: String, value: String)? {
    guard item.status == .ended else { return nil }
    switch item.endReason {
    case .periodOver:
      guard let end = item.resolved.period.to else { return nil }
      return ("활동 종료", end.day.text(.parenthesized, today: today))
    case .failed:
      guard let stage = item.resolved.schedules.first(where: { $0.record?.kind == "FAILED" })
      else { return nil }
      return (stage.title, "탈락")
    case .unknown, nil:
      return nil
    }
  }

  // MARK: 다음 날짜 묶음

  /// 줄마다의 다음 날짜(줄 오른쪽 `D-n · 무엇`과 같은 날: 다음 일정 · 발표 · 마감)가 같은 줄의 묶음(계약 02 "내 활동 줄의 날짜 묶음").
  /// `day`가 nil이면 다음 날짜가 없는 줄의 묶음(`날짜 없음`)이다
  struct NextDayGroup<Element: Identifiable & Sendable>: Identifiable, Sendable {
    let day: CalendarDay?
    var items: [Element]

    var id: String { day?.isoDate ?? "none" }
  }

  /// 줄의 다음 날짜. 줄이 `D-n · 무엇`을 보일 때만 있다(`nextLine`이 같은 조건이다). 이미 시작한 일정(`진행 중`)은 오늘로 본다.
  /// 오늘 일정이 있는 활동(홈의 `오늘` 줄)은 `hasTodayCard`로 알려 오늘로 둔다
  static func nextDay(_ item: MyActivity, today: CalendarDay, hasTodayCard: Bool = false)
    -> CalendarDay?
  {
    if hasTodayCard { return today }
    guard let next = item.next, nextLine(item, now: today.date(at: .startOfDay)) != nil
    else { return nil }
    return today.days(until: next.at.day) < 0 ? today : next.at.day
  }

  /// 같은 날짜끼리 한 묶음으로 모으고, 가까운 날짜부터 쌓고, 날짜가 없는 묶음은 맨 끝에 둔다. 묶음 안의 순서는 받은 순서를 지킨다
  static func groupByNextDay<Element: Identifiable & Sendable>(
    _ items: [Element], day dayOf: (Element) -> CalendarDay?
  ) -> [NextDayGroup<Element>] {
    var groups: [NextDayGroup<Element>] = []
    var indexByDay: [CalendarDay?: Int] = [:]
    for item in items {
      let day = dayOf(item)
      if let index = indexByDay[day] {
        groups[index].items.append(item)
      } else {
        indexByDay[day] = groups.count
        groups.append(NextDayGroup(day: day, items: [item]))
      }
    }
    return groups.sorted { lhs, rhs in
      switch (lhs.day, rhs.day) {
      case (let left?, let right?): return left.days(until: right) > 0
      case (_?, nil): return true
      default: return false
      }
    }
  }

  /// 묶음 소제목: `오늘` · `내일` · `11월 25일 (수)`(올해가 아니면 `2027년 1월 5일 (화)`) · 날짜가 없으면 `날짜 없음`
  static func dayHeading(_ day: CalendarDay?, today: CalendarDay) -> String {
    guard let day else { return "날짜 없음" }
    switch today.days(until: day) {
    case 0: return "오늘"
    case 1: return "내일"
    default: return day.text(.parenthesized, today: today)
    }
  }

  // MARK: 화면 읽기

  /// 행 하나를 화면 읽기로 읽는 글: 제목 → 상태 → 다음 일정 → 장소 → 구분 → 진행 트랙 → 조직 · 프로그램 → 종류
  /// 수료 줄의 값: `2026년 11월 16일 (월)`, 본인 기록이면 뒤에 `본인이 기록함`
  static func completionValue(_ item: MyActivity) -> String? {
    completionValue(item.completion)
  }

  /// 받은 명함의 활동 기록처럼 내 활동이 아닌 곳의 같은 수료 값
  static func completionValue(_ completion: MyCompletion?) -> String? {
    guard let completion else { return nil }
    let day = CalendarDay.today(now: completion.completedAt)
    let date = day.text(.parenthesized, today: .today())
    return completion.isSelfRecorded ? "\(date) · 본인이 기록함" : date
  }

  /// 화면에 보이는 줄과 같은 낱말 · 같은 순서로 읽는다: 오늘 일정이 있는 활동(`today`)은 다음 일정 줄 대신 `오늘 10:00 ~ 12:00` · 오늘의 장소 · 바뀐 일정 · 보강 · 끝났어요를,
  /// 참가 중 활동의 과제 줄(`tasks`)은 `과제 …`를 읽는다. `LIVE` 알약은 따로 눌리는 토글이라 줄과 따로 읽는다
  static func spoken(
    _ item: MyActivity, tasks: ActivityTasks? = nil, today: TodayTimetableCard? = nil,
    now: Date = .now
  ) -> String {
    let activity = item.activity
    var parts = [activity.name]
    if let glyph = glyph(item) { parts.append(glyph.title) }
    if let today {
      let block = today.block
      if let time = TimetableLabels.momentRange(block.from, block.to) { parts.append("오늘 \(time)") }
      if let place = ActivityLabels.placeLine(block.place) ?? placeLine(item) {
        parts.append("장소 \(place)")
      }
      if block.changed || block.makeup {
        if block.cancelled {
          parts.append(ScheduleChangeLabels.cancelled)
        } else if block.changed {
          parts.append(ScheduleChangeLabels.changed)
        }
        if block.makeup { parts.append(ScheduleChangeLabels.makeup) }
      } else if today.state == "ENDED" {
        parts.append("끝났어요")
      }
    } else {
      if let next = nextLine(item, now: now) {
        parts.append("\(next.label) \(next.spokenValue)")
      } else if let ended = endedLine(item, today: .today(now: now)) {
        parts.append("\(ended.label) \(ended.value)")
      }
      if let place = placeLine(item) { parts.append("장소 \(place)") }
    }
    if let tasks { parts.append("과제 \(MyActivityCardLabels.taskValue(tasks))") }
    if let completion = completionValue(item) { parts.append("수료 \(completion)") }
    if item.attendedAt != nil { parts.append("참여, 본인이 기록함") }
    if item.isAwaitingConfirmation { parts.append("확인 기다리는 중") }
    parts += trackLines(item).map { "\($0.name) \($0.values)" }
    if let track = MyActivityTrack.track(item, now: now) {
      parts.append(MyActivityTrack.spoken(track))
    }
    parts.append(ActivityLabels.hostLine(activity.program))
    if let kind = ProgramKind.label(for: activity.program.kind) { parts.append(kind) }
    return parts.joined(separator: ", ")
  }
}
