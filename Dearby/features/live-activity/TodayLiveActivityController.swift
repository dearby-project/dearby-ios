import ActivityKit
import Foundation
import os

/// 잠금 화면 · 다이나믹 아일랜드의 진행 중 표시(계약 02 "잠금 화면의 진행 중 표시"): 홈의 오늘 카드와 같은 데이터
/// (`GET /v1/timetables/me/today`)로 오늘 대상 활동 하나의 라이브 액티비티를 띄우고 고치고 끝낸다.
///
/// * 대상: 지금 진행 중인 활동, 없으면 가장 먼저 시작하는 활동 하나(같은 활동의 칸이 여럿이면 항목을 합친다)
/// * 보이는 때: 첫 일정 시작 1시간 전부터 마지막 일정 끝까지. 앱이 그보다 일찍 열리면 시작을 예약한다(`request(…start:)`, iOS 26)
/// * 끝: 마지막 일정이 끝난 것을 앱이 보면 "끝났어요"로 끝내고 10분 뒤 사라지게 한다. 대상이 바뀌거나 오늘 카드에서 빠지면(취소) 바로 끝낸다
/// * 갱신은 앱이 앞에 있을 때만 한다(앱 시작 · 포그라운드 · 오늘 데이터를 새로 받음, 그리고 앱이 떠 있는 동안 다음 시점마다).
///   원격 푸시(APNs)로 고치거나 시작하는 것은 서버에 없어서 하지 않는다. 그 사이의 시점 변화는 위젯이 항목 시각으로 스스로 계산한다
final class TodayLiveActivityController {
  static let shared = TodayLiveActivityController()

  /// 첫 일정 시작보다 먼저 띄우는 시간
  static let lead: TimeInterval = 60 * 60
  /// 마지막 일정이 끝난 뒤 "끝났어요"를 보이는 시간
  static let finishedLinger: TimeInterval = 10 * 60

  private var cards: [TodayTimetableCard] = []
  private var timer: Task<Void, Never>?
  private let log = Logger(subsystem: "io.wid.dearby", category: "live-activity")

  private init() {}

  /// 한 활동의 오늘
  struct Plan {
    let attributes: TodayActivityAttributes
    let state: TodayActivityAttributes.ContentState
  }

  /// 떠 있는 라이브 액티비티 하나의 값(액티비티 객체는 Sendable이 아니라 메인 액터 밖으로 넘기지 않고 id로 다시 찾는다)
  private struct Running {
    let id: String
    let activityID: String
    let state: TodayActivityAttributes.ContentState
    let staleDate: Date?
  }

  private typealias LiveActivity = ActivityKit.Activity<TodayActivityAttributes>
  private typealias Content = ActivityContent<TodayActivityAttributes.ContentState>

  /// 오늘 카드에 맞춰 띄우기 · 고치기 · 끝내기를 한다. 몇 번 불러도 같은 결과다
  func sync(_ cards: [TodayTimetableCard], now: Date = .now) async {
    self.cards = cards
    timer?.cancel()
    timer = nil
    let plans = Self.plans(from: cards)
    let target = Self.target(in: plans, now: now)
    let running = LiveActivity.activities.compactMap { activity -> Running? in
      switch activity.activityState {
      case .active, .stale, .pending:
        Running(
          id: activity.id, activityID: activity.attributes.activityID,
          state: activity.content.state, staleDate: activity.content.staleDate)
      default: nil
      }
    }
    for activity in running where activity.activityID != target?.attributes.activityID {
      let plan = plans.first { $0.attributes.activityID == activity.activityID }
      if let plan, plan.state.snapshot(at: now).phase == .ended {
        // 끝났다: "끝났어요"로 끝내고 마지막 일정 끝에서 10분 뒤 사라지게 한다(이미 지났으면 바로)
        var finished = plan.state
        finished.isFinished = true
        let dismissAt = (plan.state.end ?? now).addingTimeInterval(Self.finishedLinger)
        await Self.end(
          activity.id, content: Content(state: finished, staleDate: nil),
          policy: dismissAt > now ? .after(dismissAt) : .immediate)
      } else {
        // 대상이 바뀌었거나 오늘 카드에서 빠졌다(취소 · 로그아웃)
        await Self.end(activity.id, content: nil, policy: .immediate)
      }
    }
    guard let target else { return }
    let staleDate = target.state.snapshot(at: now).nextChange
    let content = Content(state: target.state, staleDate: staleDate)
    let same = running.filter { $0.activityID == target.attributes.activityID }
    if let existing = same.first {
      // 같은 활동이 둘 떠 있으면(앞선 실행이 겹쳤을 때) 하나만 남긴다
      for extra in same.dropFirst() {
        await Self.end(extra.id, content: nil, policy: .immediate)
      }
      if existing.state != content.state || existing.staleDate != staleDate {
        await Self.update(existing.id, content: content)
      }
    } else {
      start(target, content: content, now: now)
    }
    scheduleNextSync(after: [staleDate, target.state.end].compactMap { $0 }.min(), now: now)
  }

  private nonisolated static func end(
    _ id: String, content: Content?, policy: ActivityUIDismissalPolicy
  ) async {
    await LiveActivity.activities.first { $0.id == id }?.end(content, dismissalPolicy: policy)
  }

  private nonisolated static func update(_ id: String, content: Content) async {
    await LiveActivity.activities.first { $0.id == id }?.update(content)
  }

  private func start(_ plan: Plan, content: Content, now: Date) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      if let first = plan.state.start, first.addingTimeInterval(-Self.lead) > now {
        // 1시간 전보다 일찍 열렸다: 그때 뜨도록 예약한다. 예약한 시작은 알림으로 한 번 알린다
        let next = plan.state.items.first
        _ = try LiveActivity.request(
          attributes: plan.attributes, content: content, pushType: nil, style: .standard,
          alertConfiguration: AlertConfiguration(
            title: LocalizedStringResource(stringLiteral: plan.attributes.activityName),
            body: LocalizedStringResource(
              stringLiteral: ["1시간 뒤 시작해요", next?.displayTitle].compactMap { $0 }.joined(
                separator: " · ")),
            sound: .default),
          start: first.addingTimeInterval(-Self.lead))
      } else {
        _ = try LiveActivity.request(attributes: plan.attributes, content: content, pushType: nil)
      }
    } catch {
      log.error("라이브 액티비티를 띄우지 못했다: \(error.localizedDescription, privacy: .public)")
    }
  }

  /// 앱이 떠 있는 동안 다음 시점(지금 항목의 끝 · 다음 시작 · 마지막 끝)에 다시 맞춘다. 앱이 멈춰 있으면 깨어날 때 돈다
  private func scheduleNextSync(after date: Date?, now: Date) {
    guard let date else { return }
    let delay = max(date.timeIntervalSince(now), 1)
    timer = Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      guard !Task.isCancelled, let self else { return }
      await self.sync(self.cards)
    }
  }

  // MARK: 오늘 카드 → 상태

  /// 활동마다 하나(카드 순서). 같은 활동의 칸이 여럿이면 항목을 합친다
  static func plans(from cards: [TodayTimetableCard]) -> [Plan] {
    var order: [String] = []
    var names: [String: String] = [:]
    var items: [String: [TodayActivityItem]] = [:]
    for card in cards where !card.block.cancelled {
      let id = card.block.activityId
      if names[id] == nil {
        order.append(id)
        names[id] = card.block.activityName
      }
      items[id, default: []] += Self.items(of: card.block)
    }
    return order.compactMap { id in
      guard let list = items[id], !list.isEmpty, let name = names[id] else { return nil }
      return Plan(
        attributes: TodayActivityAttributes(activityID: id, activityName: name),
        state: .init(items: list))
    }
  }

  /// 지금 진행 중인 활동, 없으면 가장 먼저 시작하는 활동. 모두 끝났으면 nil
  static func target(in plans: [Plan], now: Date) -> Plan? {
    let open = plans.filter { $0.state.snapshot(at: now).phase != .ended }
    return open.first { $0.state.snapshot(at: now).phase == .live }
      ?? open.min { ($0.state.start ?? .distantFuture) < ($1.state.start ?? .distantFuture) }
  }

  /// 칸의 항목. 시간표가 없는 칸은 전체 시간과 장소만 한 항목으로 둔다(계약)
  static func items(of block: TimetableBlock) -> [TodayActivityItem] {
    let blockPlace = ActivityLabels.placeLine(block.place)
    guard !block.entries.isEmpty else {
      guard let from = block.from else { return [] }
      let start = from.day.date(at: from.time ?? .startOfDay)
      // 시각을 모르는 시작은 00:00, 끝은 23:59로 본다(계약의 표시 규칙)
      let end = (block.to?.day ?? from.day).date(at: block.to?.time ?? .endOfDay)
      guard end > start else { return [] }
      return [
        TodayActivityItem(
          title: ActivityLabels.nonEmpty(block.title) ?? "오늘 일정", choiceCount: nil,
          isBreak: false, start: start, end: end, place: blockPlace,
          online: block.onlineUrl != nil)
      ]
    }
    return block.entries.compactMap { entry in
      guard let start = date(entry.startAt, entry.start, block: block),
        let end = date(entry.endAt, entry.end, block: block), end > start
      else { return nil }
      if entry.isChoice {
        return TodayActivityItem(
          title: nil, choiceCount: entry.count ?? 0, isBreak: false, start: start, end: end,
          place: nil, online: false)
      }
      guard let item = entry.item else { return nil }
      return TodayActivityItem(
        title: item.title, choiceCount: nil, isBreak: item.isBreak, start: start, end: end,
        place: item.isBreak ? nil : (ActivityLabels.nonEmpty(item.place?.name) ?? blockPlace),
        online: item.online)
    }
  }

  /// 항목 시각. 날짜로 옮긴 값이 없으면 칸의 시작 날짜에서 며칠째로 센다
  private static func date(
    _ moment: ActivityMoment?, _ relative: TimetableMoment?, block: TimetableBlock
  ) -> Date? {
    if let moment, let time = moment.time { return moment.day.date(at: time) }
    guard let relative, let day = block.from?.day.adding(days: relative.day) else { return nil }
    return day.date(at: relative.time)
  }
}
