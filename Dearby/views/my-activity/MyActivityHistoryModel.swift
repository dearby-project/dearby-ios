import Foundation
import Observation

/// 참여 이력의 화면 흐름(시안 ⑧-0 · ⑧-0b): 보이는 맨 위 날짜 알기, 날짜 피커 열기, 고른 날짜로 가기.
/// 목록은 날짜 묶음(`MyActivityLabels.DayGroup`)이고 묶음 id는 날짜(`yyyy-MM-dd`)다
@Observable
final class MyActivityHistoryModel {
  /// 날짜 피커 말풍선이 열려 있다
  var showsPicker = false
  /// 화면이 스크롤해야 할 묶음 id. 화면이 받으면 비운다
  var scrollTarget: String?
  /// 보이는 맨 위 묶음의 id. 고정 헤더가 그 날짜를 쓴다. 보이는 행이 없으면 nil이고 헤더는 첫 묶음을 쓴다
  private(set) var topGroupID: String?

  @ObservationIgnored private var order: [String] = []
  @ObservationIgnored private var visibleRows: [String: Int] = [:]
  @ObservationIgnored private var didScrollToToday = false

  /// 받은 목록이 바뀔 때
  func update(groups: [MyActivityLabels.DayGroup]) {
    order = groups.map(\.id)
    refreshTop()
  }

  /// 행이 화면에 들어오고 나갈 때(묶음마다 보이는 행 수를 센다)
  func rowAppeared(in groupID: String) {
    visibleRows[groupID, default: 0] += 1
    refreshTop()
  }

  func rowDisappeared(in groupID: String) {
    visibleRows[groupID] = max((visibleRows[groupID] ?? 0) - 1, 0)
    refreshTop()
  }

  /// 처음 받은 목록이 보일 때 한 번만 오늘 또는 그 뒤 가장 가까운 날짜로 간다(시안 "오늘 근처가 처음 보이는 위치").
  /// 새로 고침이 위치를 바꾸지 않게 한 번뿐이다
  func scrollToTodayOnce(in groups: [MyActivityLabels.DayGroup], today: CalendarDay) {
    guard !didScrollToToday, !groups.isEmpty else { return }
    didScrollToToday = true
    scrollTarget = Self.target(in: groups, onOrAfter: today)
  }

  /// 피커에서 날짜를 고르면 바로 그 날짜(없으면 다음 활동)로 스크롤하고 닫는다
  func pick(_ day: CalendarDay, in groups: [MyActivityLabels.DayGroup]) {
    showsPicker = false
    scrollTarget = Self.target(in: groups, onOrAfter: day)
  }

  /// 그 날짜 또는 그 뒤 가장 가까운 묶음, 뒤가 없으면 마지막 묶음
  private static func target(in groups: [MyActivityLabels.DayGroup], onOrAfter day: CalendarDay)
    -> String?
  {
    (groups.first { day.days(until: $0.day) >= 0 } ?? groups.last)?.id
  }

  private func refreshTop() {
    let top = order.first { visibleRows[$0, default: 0] > 0 }
    if top != topGroupID { topGroupID = top }
  }
}
