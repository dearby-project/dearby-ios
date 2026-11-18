import Foundation

/// 선발 결과 묻기(시안 ㉖, 계약 02 "본인 기록", 서버 participation.md "단계 기록"): 지원함에 담은 활동의 지금 선발 단계에서
/// 발표 시각이 지났는데 결과를 남기지 않았으면 행 아래와 활동 상세 첫 카드가 `통과` · `탈락` · `아직 몰라요`를 묻는다.
/// 발표 시각은 시각이 있으면 그 시각, 날짜만이면 그날 18:00이다. 합격 · 불합격 선택지가 없는 단계는 묻지 않고
/// 자동으로 표시하지도 않는다(사용자가 남긴 기록만). Android와 같은 규칙이다
nonisolated enum StagePrompt {
  struct Question: Hashable, Sendable, Identifiable {
    let activityID: String
    let scheduleID: String
    /// 단계 이름(`서류 발표`)
    let title: String
    let passedOptionID: String
    let failedOptionID: String
    /// 발표 시각(시각이 없으면 그날 18:00)
    let announcedAt: Date

    var id: String { scheduleID }

    /// 카드 라벨: 발표 당일이면 `오늘 · 서류 발표`(DayCount), 지났으면 `1일 지남 · 서류 발표`
    func label(today: CalendarDay = .today()) -> String {
      let days = CalendarDay.today(now: announcedAt).days(until: today)
      return days <= 0 ? "\(DayCount.today) · \(title)" : "\(days)일 지남 · \(title)"
    }
  }

  /// 날짜만 있는 발표의 기준 시각
  static let defaultTime = ClockTime(hour: 18, minute: 0) ?? .endOfDay

  /// 이 내 활동이 지금 묻는 질문. 없으면 nil
  static func question(_ item: MyActivity, now: Date = .now) -> Question? {
    guard item.saveType == .applied, item.status == .selecting, item.approvalStatus == nil,
      let stageID = item.currentStageId,
      let schedule = item.resolved.schedules.first(where: {
        $0.id == stageID && $0.phase == .selection
      }),
      schedule.record == nil,
      let passed = schedule.statusOptions.first(where: { $0.kind == "PASSED" }),
      let failed = schedule.statusOptions.first(where: { $0.kind == "FAILED" }),
      let from = schedule.from
    else { return nil }
    let announcedAt = from.day.date(at: from.time ?? defaultTime)
    guard announcedAt <= now else { return nil }
    return Question(
      activityID: item.activityId, scheduleID: schedule.id, title: schedule.title,
      passedOptionID: passed.id, failedOptionID: failed.id, announcedAt: announcedAt)
  }
}
