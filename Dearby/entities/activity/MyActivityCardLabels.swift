import DearbyCore
import Foundation

/// 홈 "지원 중" · "참가 중" 카드의 글(계약 02 "홈의 오늘과 내 활동", 시안 14, 웹 · Android와 같은 규칙). 모두 서울 달력 기준이고 `now`를 받는 순수 함수다.
/// 값은 서버가 응답을 만든 시각에 계산한 것이다
nonisolated enum MyActivityCardLabels {
  /// 카드 오른쪽 위 배지의 글(`D-3 · 발표`)과 화면 읽기 글(`3일 후 발표`)
  struct Badge: Hashable, Sendable {
    let text: String
    let spoken: String
  }

  /// 선발 진행 막대의 칸 하나
  struct StageCell: Hashable, Sendable {
    enum State: Sendable { case past, current, upcoming }

    let name: String
    let state: State
  }

  /// 지원 중 카드가 그리는 것: 선발 단계가 여럿이면 막대, 아니면 `승인 대기`와 알림 안내
  enum ApplyingProgress: Hashable, Sendable {
    case stages([StageCell])
    case pending
  }

  /// 지원 중: 선발 중인 활동(승인 대기 포함)을 발표(다음 일정)가 가까운 순으로. 다음 일정이 없는 것은 뒤
  static func applying(_ items: [MyActivity]) -> [MyActivity] {
    items.filter { $0.status == .selecting }.sorted { nextDate($0) < nextDate($1) }
  }

  /// 참가 중: 확정된 활동(참여 중 · 대기 중) 가운데 오늘 카드에 나오지 않은 것을 다음 일정이 가까운 순으로
  static func participating(_ items: [MyActivity], todayIDs: Set<String>) -> [MyActivity] {
    items.filter {
      ($0.status == .participating || $0.status == .waiting) && !todayIDs.contains($0.activityId)
    }.sorted { nextDate($0) < nextDate($1) }
  }

  private static func nextDate(_ item: MyActivity) -> Date { nextInstant(item) ?? .distantFuture }

  /// 다음 일정의 시각. 마감 · 끝은 시각이 없으면 23:59, 시작 · 일정은 00:00으로 본다
  static func nextInstant(_ item: MyActivity) -> Date? {
    guard let next = item.next, next.type != .unknown else { return nil }
    let isEnd = next.type == .recruitmentEnd || next.type == .periodEnd
    return next.at.day.date(at: next.at.time ?? (isEnd ? .endOfDay : .startOfDay))
  }

  /// 배지의 "무엇인지": 일정이면 그 일정의 제목(`적성진단` · `서류 발표`), 나머지는 종류의 이름
  private static func what(_ item: MyActivity) -> String? {
    guard let next = item.next else { return nil }
    switch next.type {
    case .schedule:
      let schedule = item.resolved.schedules.first { $0.id == next.scheduleId }
      return ActivityLabels.nonEmpty(schedule?.title) ?? "일정"
    case .recruitmentStart: return "모집 시작"
    case .recruitmentEnd: return "마감"
    case .periodStart: return "시작"
    case .periodEnd: return "종료"
    case .unknown: return nil
    }
  }

  private static func badge(at date: Date, what: String, now: Date) -> Badge? {
    guard
      let value = countdownText(
        now: Int64(now.timeIntervalSince1970), target: Int64(date.timeIntervalSince1970))
    else { return nil }
    let spoken = value.hasPrefix("D-") ? "\(value.dropFirst(2))일 후" : value
    return Badge(text: "\(value) · \(what)", spoken: "\(spoken) \(what)")
  }

  /// 지원 중 카드의 배지 `D-3 · 발표`. 다음 일정이 없거나 이미 지났으면 nil(앱 참여 승인 대기에는 다음 일정이 없다)
  static func applyingBadge(_ item: MyActivity, now: Date = .now) -> Badge? {
    guard let date = nextInstant(item), let what = what(item) else { return nil }
    return badge(at: date, what: what, now: now)
  }

  /// 선발 일정이 둘 이상이면 가로 막대의 칸(선발 일정만, 지난 칸 · 지금 칸 · 남은 칸), 하나뿐이거나 승인 대기면 `.pending`
  static func progress(_ item: MyActivity) -> ApplyingProgress {
    if item.approvalStatus != nil { return .pending }
    let selection = item.resolved.schedules.filter { $0.phase == .selection }
    guard selection.count >= 2 else { return .pending }
    // 모집이 열려 있는 동안은 첫 단계가 시작하기 전이라 지금 칸이 없다
    let isRecruiting = [.open, .upcoming].contains(item.activity.recruitmentStatus)
    let current = isRecruiting ? -1 : (selection.firstIndex { $0.id == item.currentStageId } ?? -1)
    return .stages(
      selection.enumerated().map { index, schedule in
        StageCell(
          name: schedule.title,
          state: index < current ? .past : (index == current ? .current : .upcoming))
      })
  }

  /// 막대를 읽는 글: `선발 3단계 중 2단계, 코딩테스트`(지금 칸이 없으면 단계 수만)
  static func stagesSpoken(_ cells: [StageCell]) -> String {
    guard let current = cells.firstIndex(where: { $0.state == .current }) else {
      return "선발 \(cells.count)단계"
    }
    return "선발 \(cells.count)단계 중 \(current + 1)단계, \(cells[current].name)"
  }

  /// 참가 중 카드의 배지 `D-4 · 과제`: 아직 내지 않은 과제의 마감과 다음 일정 가운데 가까운 쪽
  static func participatingBadge(_ item: MyActivity, tasks: ActivityTasks?, now: Date = .now)
    -> Badge?
  {
    let due = tasks?.nextDue.flatMap { $0 > now ? $0 : nil }
    let next = nextInstant(item).flatMap { $0 > now ? $0 : nil }
    let what = what(item)
    if let due, what == nil || (next.map { due <= $0 } ?? true) {
      return badge(at: due, what: "과제", now: now)
    }
    if let next, let what { return badge(at: next, what: what, now: now) }
    return nil
  }

  /// 정보 줄의 이름표와 값: 다음 일정의 이름과 `날짜 · 장소`(`적성진단` · `11월 21일 (토) · 온라인`). `genericSchedule`이면 일정 이름 대신 `다음 일정`(참가 중 카드).
  /// 다음 일정이 없으면 nil
  static func nextInfo(
    _ item: MyActivity, today: CalendarDay = .today(), genericSchedule: Bool = false
  ) -> (label: String, value: String)? {
    guard let next = item.next else { return nil }
    let label: String
    switch next.type {
    case .schedule: label = genericSchedule ? "다음 일정" : (what(item) ?? "일정")
    case .periodStart: label = genericSchedule ? "다음 일정" : "활동 시작"
    case .recruitmentStart: label = "모집 시작"
    case .recruitmentEnd: label = "마감"
    case .periodEnd: label = "종료"
    case .unknown: return nil
    }
    let value = [
      ActivityLabels.momentText(next.at, today: today),
      ActivityLabels.placeLine(item.resolved.place),
    ].compactMap(\.self).joined(separator: " · ")
    return (label, value)
  }

  /// 참가 중 카드의 과제 줄 값: `3주차 4개 중 1개를 냈어요`(챕터가 없으면 `4개 중 …`)
  static func taskValue(_ tasks: ActivityTasks) -> String {
    let head = tasks.chapter.map { "\($0) " } ?? ""
    return "\(head)\(tasks.total)개 중 \(tasks.submitted)개를 냈어요"
  }

  /// 참가 중 카드의 진행 막대: 지원 · 선발 · 활동 일정 가운데 보이는 칸(`MyActivityTrack`). 칸이 없으면 nil
  static func participatingCells(_ item: MyActivity, now: Date = .now) -> [StageCell]? {
    MyActivityTrack.track(item, now: now)?.stages.map { stage in
      StageCell(
        name: stage.title,
        state: stage.state == .past ? .past : (stage.state == .current ? .current : .upcoming))
    }
  }
}
