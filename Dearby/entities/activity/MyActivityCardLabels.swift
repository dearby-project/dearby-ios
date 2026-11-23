import DearbyCore
import Foundation

/// 홈 "지원 중" · "참가 중" 묶음의 고르기와 정렬(계약 02 "홈의 오늘과 내 활동", 웹 · Android와 같은 규칙). 모두 서울 달력 기준이다.
/// 값은 서버가 응답을 만든 시각에 계산한 것이다
nonisolated enum MyActivityCardLabels {
  /// 지원 중: 선발 중인 활동(승인 대기 포함)을 발표(다음 일정)가 가까운 순으로. 다음 일정이 없는 것은 뒤.
  /// 지난 활동에 낸 참여 확인 요청(`AWAITING_CONFIRMATION`)은 지원이 아니라 활동 기록이라 홈에 넣지 않는다
  static func applying(_ items: [MyActivity]) -> [MyActivity] {
    items.filter { $0.status == .selecting }
      .sorted { nextDate($0) < nextDate($1) }
  }

  /// 참가 중: 확정된 활동(참여 중 · 대기 중) 가운데 홈 맨 위 Live 카드로 올라가지 않은 것을(`todayIDs`는 Live 카드의 활동) 다음 일정이 가까운 순으로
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

  /// 참가 중 행의 과제 줄 값: `3주차 4개 중 1개를 냈어요`(챕터가 없으면 `4개 중 …`)
  static func taskValue(_ tasks: ActivityTasks) -> String {
    let head = tasks.chapter.map { "\($0) " } ?? ""
    return "\(head)\(tasks.total)개 중 \(tasks.submitted)개를 냈어요"
  }
}
