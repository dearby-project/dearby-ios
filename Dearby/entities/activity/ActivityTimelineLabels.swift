import DearbyCore
import Foundation

/// 선발 과정 카드 · 일정 카드의 글과 줄(웹 `entities/activity/lib/timeline.ts`와 같은 판정 · 문구, 웹 docs/flows/activity.md)
nonisolated enum ActivityTimelineLabels {
  /// 타임라인의 한 줄. `dim`이면 흐리게 둔다(탈락 뒤의 단계)
  struct Row: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let when: String
    var dday: String?
    var dim = false
    /// 이름 옆 표시(보강으로 표시한 일정의 `보강`)
    var badge: String?
    /// 누르면 여는 일정 상세(일정 줄만)
    var stop: ScheduleStop?
  }

  // MARK: 판정

  /// 지원자(지원함으로 담은 내 구분)의 선발 과정인지: 단계에 내 진행 상태가 붙어 있다
  static func isApplicant(_ selection: TimelineSelection) -> Bool {
    selection.stages.contains { $0.status != nil }
  }

  /// 선발을 모두 지난 확정된 참가자(모든 단계가 `PASSED`). 이때는 선발 과정을 보이지 않는다
  static func isConfirmed(_ selection: TimelineSelection) -> Bool {
    !selection.stages.isEmpty && selection.stages.allSatisfy { $0.status == .passed }
  }

  static func failedStage(_ selection: TimelineSelection) -> SelectionStage? {
    selection.stages.first { $0.status == .failed }
  }

  static func currentStage(_ selection: TimelineSelection) -> SelectionStage? {
    selection.stages.first { $0.id == selection.currentStageId }
      ?? selection.stages.first { $0.status == .current }
  }

  /// 선발 중인 지원자: 진행 상태가 있고 탈락하지도 확정되지도 않았다
  static func isSelecting(_ selection: TimelineSelection) -> Bool {
    isApplicant(selection) && !isConfirmed(selection) && failedStage(selection) == nil
  }

  // MARK: 선발 과정

  /// 접힌 모습의 지금 상태 한 줄. 단계가 하나뿐이면 `승인 대기`(계약: 막대 없이)
  static func statusText(_ selection: TimelineSelection) -> String {
    if let failed = failedStage(selection) { return "\(failed.name)에서 불합격했어요" }
    if selection.stages.count == 1 { return "승인 대기" }
    guard let current = currentStage(selection) else { return "선발 중이에요" }
    return selection.awaitingResult ? "\(current.name) 결과를 기다리고 있어요" : "\(current.name) 단계예요"
  }

  /// 다음 날짜 한 줄: `11월 19일 (목) 발표 예정` · `11월 25일 (수) 14:00 예정`. 모르면 nil
  static func nextText(_ selection: TimelineSelection, today: CalendarDay) -> String? {
    guard let next = selection.next else { return nil }
    let day = next.at.day.text(.parenthesized, today: today)
    if next.isAnnouncement { return "\(day) 발표 예정" }
    return next.at.time.map { "\(day) \($0.text) 예정" } ?? "\(day) 예정"
  }

  /// 다음 날짜까지 남은 시간(`D-3` · `4시간 19분 후`). 발표는 그날이 끝날 때까지, 진행 일정은 시작까지 센다. 지났거나 모르면 nil
  static func nextDday(_ selection: TimelineSelection, now: Date) -> String? {
    guard let next = selection.next else { return nil }
    let time = next.at.time ?? (next.isAnnouncement ? .endOfDay : .startOfDay)
    return countdown(to: next.at.day.date(at: time), now: now).map {
      DayCount.badge($0, what: next.isAnnouncement ? "발표" : "진행")
    }
  }

  /// 화면 읽기의 진행 막대 한 줄: `3단계 중 2단계, 코딩테스트, 결과 대기`
  static func progressLabel(_ selection: TimelineSelection) -> String {
    let stages = selection.stages
    let failed = failedStage(selection)
    guard let stage = failed ?? currentStage(selection),
      let index = stages.firstIndex(of: stage)
    else { return "선발 \(stages.count)단계" }
    let head = "\(stages.count)단계 중 \(index + 1)단계, \(stage.name)"
    if failed != nil { return "\(head), 불합격" }
    return "\(head), \(selection.awaitingResult ? "결과 대기" : "진행 중")"
  }

  /// 단계의 날짜 글: 진행 일시 · 기간, 뒤에 `11월 19일 (목) 발표`. 날짜를 가렸거나 모르면 빈 글
  static func stageWhen(_ stage: SelectionStage, today: CalendarDay) -> String {
    let announced = stage.announcement.flatMap { spanText($0, today: today) }
    return join(
      stage.steps.map { spanText($0, today: today) } + [announced.map { "\($0) 발표" }])
  }

  /// 날짜 목록의 단계 줄: 지난 단계 `합격`, 탈락한 단계 `불합격`, 지금 단계는 결과를 기다리면 그 말과 남은 날. 탈락 뒤의 단계는 흐리게
  static func stageRows(_ selection: TimelineSelection, today: CalendarDay, now: Date) -> [Row] {
    let failed = failedStage(selection) != nil
    return selection.stages.map { stage in
      let current = stage.status == .current
      let note: String? =
        switch stage.status {
        case .passed: "합격"
        case .failed: "불합격"
        case .current where selection.awaitingResult: "결과를 기다리고 있어요"
        default: nil
        }
      return Row(
        id: stage.id, title: stage.name, when: join([stageWhen(stage, today: today), note]),
        dday: current ? nextDday(selection, now: now) : nil,
        dim: failed && stage.status == .upcoming)
    }
  }

  /// 날짜 목록 맨 앞의 모집 줄. 방문자는 남은 날 배지, 지원자는 ` · 지원했어요`(배지 없음)
  static func recruitmentRow(
    _ activity: Activity, applicant: Bool, today: CalendarDay, now: Date
  ) -> Row? {
    guard let point = ActivityLabels.recruitmentPoint(activity.recruitment, today: today) else {
      return nil
    }
    return Row(
      id: "recruitment", title: point.title,
      when: applicant ? "\(point.when) · 지원했어요" : point.when,
      dday: applicant
        ? nil
        : ActivityLabels.headCountdown(
          status: activity.recruitmentStatus, recruitment: activity.recruitment, now: now
        ).map {
          DayCount.badge(
            $0.text, what: activity.recruitmentStatus == .upcoming ? "시작" : "마감")
        })
  }

  // MARK: 일정 카드

  /// 일정 카드의 "활동" 줄: 개강 → 활동 일정(반복이면 `매주 월·화·수 10:00 ~ 18:00`, 하나뿐이면 이름이 `정규 일정`) → 수료.
  /// 일정마다 장소가 다른 활동(`showsPlace`)이면 줄마다 그 일정의 장소 이름(활동 장소를 물려받은 것 포함)을 보이고,
  /// 모두 같은 장소면 지금처럼 일정에 따로 적은 장소만 보인다
  static func activityRows(
    period: ActivityRange?, schedules: [ActivitySchedule], today: CalendarDay,
    activityPlace: ActivityPlace? = nil, showsPlace: Bool = false
  ) -> [Row] {
    let regularCount = schedules.count { $0.repeat != nil }
    var rows: [Row] = []
    if let from = period?.from {
      rows.append(Row(id: "start", title: "개강", when: from.day.text(.parenthesized, today: today)))
    }
    for schedule in schedules {
      let stop = SchedulePlaces.stop(schedule, activityPlace: activityPlace, today: today)
      if schedule.repeat != nil {
        rows.append(
          Row(
            id: schedule.id, title: regularCount == 1 ? "정규 일정" : schedule.title,
            when: join(
              [repeatText(schedule)]
                + (showsPlace
                  ? SchedulePlaces.lineParts(stop)
                  : [ActivityLabels.placeLine(schedule.place)]
                    + [schedule.onlineUrl == nil ? nil : "온라인"])),
            stop: stop))
      } else {
        rows.append(
          Row(
            id: schedule.id, title: schedule.title,
            when: join(
              [ActivityLabels.scheduleWhen(schedule, today: today)]
                + (showsPlace
                  ? SchedulePlaces.lineParts(stop) : ActivityLabels.schedulePlace(schedule))),
            badge: schedule.makeup ? ScheduleChangeLabels.makeup : nil, stop: stop))
      }
    }
    if let to = period?.to {
      rows.append(Row(id: "end", title: "수료", when: to.day.text(.parenthesized, today: today)))
    }
    return rows
  }

  /// 반복 일정 한 줄(디자인 시스템 `formatRepeat`와 같은 글자): `매주 월·화·수·목·금 10:00 ~ 18:00` · `2주마다` · `매월 셋째 주 토요일`
  static func repeatText(_ schedule: ActivitySchedule) -> String? {
    guard let rule = schedule.repeat, let from = schedule.from else { return nil }
    let unit: String
    let every: String
    switch rule.frequency {
    case .daily: (unit, every) = ("일", "매일")
    case .weekly: (unit, every) = ("주", "매주")
    case .monthly: (unit, every) = ("개월", "매월")
    case .yearly: (unit, every) = ("년", "매년")
    case .unknown: return nil
    }
    var parts = [rule.interval == 1 ? every : "\(rule.interval)\(unit)마다"]
    if rule.frequency == .weekly, !rule.weekdays.isEmpty {
      parts.append(
        weekdays.filter { rule.weekdays.contains($0.day) }.map(\.short).joined(separator: "·"))
    }
    if rule.frequency == .yearly, rule.month != nil || rule.monthly != nil {
      parts.append("\(rule.month ?? from.day.month)월")
      parts.append(monthlyText(rule.monthly) ?? "\(from.day.day)일")
    } else if rule.frequency == .monthly, let text = monthlyText(rule.monthly) {
      parts.append(text)
    }
    var text = parts.joined(separator: " ")
    if let start = from.time {
      text += schedule.to?.time.map { " \(start.text) ~ \($0.text)" } ?? " \(start.text)"
    }
    return text
  }

  /// 고른 항목의 이름을 묶음 순서대로 이은 글: `서울 · AI 과정`. 고른 것이 없으면 빈 글
  static func chosenTrackText(_ choice: TrackChoice) -> String {
    choice.groups.flatMap { group in group.tracks.filter { choice.trackIds.contains($0.id) } }
      .map(\.name).joined(separator: " · ")
  }

  // MARK: 트랙 정원 · 가리기(서버 activity.md "트랙 설정")

  /// 바꿀 수 없는 구분: 확정된 참가자에게 다른 트랙의 일정을 가린 구분(서버가 그 구분은 `trackIds`와 상관없이 내 트랙으로 계산한다).
  /// 타임라인의 묶음에는 가리기가 실리지 않아 활동 한 건의 묶음에서 찾는다
  static func lockedGroupIDs(_ timeline: ActivityTimeline, activity: Activity) -> Set<String> {
    guard isConfirmed(timeline.selection), timeline.trackChoice.myTrackIds != nil else { return [] }
    let hidden = Set(activity.trackGroups.filter(\.hideOtherTracks).map(\.id))
    return Set(timeline.trackChoice.groups.map(\.id)).intersection(hidden)
  }

  /// 트랙 id → 정원(정원을 둔 트랙만)
  static func capacities(_ activity: Activity) -> [String: Int] {
    Dictionary(
      activity.trackGroups.flatMap(\.tracks).compactMap { track in
        track.capacity.map { (track.id, $0) }
      }, uniquingKeysWith: { first, _ in first })
  }

  /// 트랙의 정원 글(`정원 30명`). 정원이 없으면 nil. 남은 자리는 서버가 주지 않아 쓰지 않는다
  static func capacityText(_ capacity: Int?) -> String? {
    capacity.map { "정원 \($0)명" }
  }

  // MARK: 공통

  /// 일정 한 줄의 날짜 글(웹 `spanText`): 글자 날짜는 그대로, 하루 안의 시간 범위는 `14:00 ~ 16:00`. 모르면 nil
  static func spanText(_ step: StageStep, today: CalendarDay) -> String? {
    if let label = ActivityLabels.nonEmpty(step.dateLabel) { return label }
    guard let from = step.from else { return nil }
    return ActivityLabels.rangeText(from: from, to: step.to, today: today)
  }

  /// 조각을 가운뎃점으로 잇는다. 빈 조각은 빼고 같은 낱말은 한 번만
  static func join(_ parts: [String?]) -> String {
    var seen = Set<String>()
    return parts.compactMap { $0 }.filter { !$0.isEmpty && seen.insert($0).inserted }
      .joined(separator: " · ")
  }

  private static func countdown(to target: Date, now: Date) -> String? {
    countdownText(
      now: Int64(now.timeIntervalSince1970), target: Int64(target.timeIntervalSince1970))
  }

  private static let weekdays: [(day: ScheduleWeekday, short: String)] = [
    (.sunday, "일"), (.monday, "월"), (.tuesday, "화"), (.wednesday, "수"), (.thursday, "목"),
    (.friday, "금"), (.saturday, "토"),
  ]

  private static func monthlyText(_ monthly: RepeatMonthly?) -> String? {
    guard let monthly else { return nil }
    if let day = monthly.day { return "\(day)일" }
    guard let nth = monthly.nth, let weekday = monthly.weekday,
      let short = weekdays.first(where: { $0.day == weekday })?.short
    else { return nil }
    let names = [1: "첫째 주", 2: "둘째 주", 3: "셋째 주", 4: "넷째 주", -1: "마지막 주"]
    return "\(names[nth] ?? "마지막 주") \(short)요일"
  }
}
