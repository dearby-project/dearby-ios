import ActivityKit
import Foundation
import Observation
import os

/// 잠금 화면 · 다이나믹 아일랜드의 진행 중 표시(계약 02 "잠금 화면의 진행 중 표시"): 홈의 오늘 카드와 같은 데이터
/// (`GET /v1/timetables/me/today`)로 오늘 대상 활동 하나의 라이브 액티비티를 띄우고 고치고 끝낸다.
///
/// * 대상: 지금 진행 중인 활동, 없으면 가장 먼저 시작하는 활동 하나(같은 활동의 칸이 여럿이면 항목을 합친다)
/// * 보이는 때: 첫 일정 시작 30분 전부터 마지막 일정 끝까지(2026-11-17 평가 반영: 8시간을 넘으면 30분 이상 빈 시간에서 끊어 다음 일정 30분 전에 다시 띄운다). 앱이 그보다 일찍 열리면 시작을 예약한다(`request(…start:)`, iOS 26)
/// * 사용자가 홈 내 활동 줄의 `LIVE` 알약(로고 아래)이나 Live 카드의 알약을 누르면 30분 전 규칙과 상관없이 그 활동을 바로 띄우고(`pin`), 다시 눌러 끝낸다(`unpin`).
///   누른 것은 그날(서울 날짜) 동안 기기에 기억한다: 띄운 활동은 대상이 아니어도 `sync`가 끝내지 않고, 끈 활동은 자동 시작이 그날 다시 띄우지 않는다
/// * 끝: 마지막 일정이 끝난 것을 앱이 보면 "끝났어요"로 끝내고 10분 뒤 사라지게 한다. 대상이 바뀌거나 오늘 카드에서 빠지면(취소) 바로 끝낸다
/// * 갱신은 앱이 앞에 있을 때만 한다(앱 시작 · 포그라운드 · 오늘 데이터를 새로 받음, 그리고 앱이 떠 있는 동안 다음 시점마다).
///   원격 푸시(APNs)로 고치거나 시작하는 것은 서버에 없어서 하지 않는다. 그 사이의 시점 변화는 위젯이 항목 시각으로 스스로 계산한다
@Observable
final class TodayLiveActivityController {
  static let shared = TodayLiveActivityController()

  /// 지금 떠 있는 라이브 액티비티의 활동 id(홈의 `LIVE` 알약이 켜진 모양이 되고, 이 활동이 홈 맨 위 Live 카드가 된다)
  private(set) var shownIDs: Set<String> = []
  /// 시스템 설정에서 이 앱의 라이브 액티비티가 켜져 있는지. 꺼져 있으면 홈의 `LIVE` 알약을 꺼진 모양으로 두고, 누르면 안내와 설정 열기를 보인다
  private(set) var isEnabled = ActivityAuthorizationInfo().areActivitiesEnabled

  /// 첫 일정 시작보다 먼저 띄우는 시간
  static let lead: TimeInterval = 30 * 60
  /// 라이브 액티비티 하나가 보이는 길이의 한도(Apple HIG: 8시간을 넘지 않는 일에 맞다). 넘으면 30분 이상 빈 시간에서 끊어 다음 일정 30분 전에 다시 띄운다
  static let maxSpan: TimeInterval = 8 * 60 * 60
  /// 일정 사이가 이만큼 이상 비어야 끊을 수 있다
  static let minGap: TimeInterval = 30 * 60
  /// 마지막 일정이 끝난 뒤 "끝났어요"를 보이는 시간
  static let finishedLinger: TimeInterval = 10 * 60

  @ObservationIgnored private var cards: [TodayTimetableCard] = []
  @ObservationIgnored private var timer: Task<Void, Never>?
  @ObservationIgnored private let log = Logger(
    subsystem: "io.wid.dearby", category: "live-activity")
  @ObservationIgnored private let defaults = UserDefaults.standard

  private init() {
    // 설정에서 켜고 끄는 것을 따라간다
    Task { [weak self] in
      for await enabled in ActivityAuthorizationInfo().activityEnablementUpdates {
        self?.isEnabled = enabled
      }
    }
  }

  // MARK: 사용자가 누른 것(그날만 기억한다)

  private struct Choices: Codable {
    /// 서울 날짜. 다른 날이면 비운 것으로 본다
    var day: String
    var started: [String] = []
    var stopped: [String] = []
  }

  private static let choicesKey = "todayLiveActivity.choices"

  private var choices: Choices {
    get {
      let today = CalendarDay.today().isoDate
      if let data = defaults.data(forKey: Self.choicesKey),
        let saved = try? JSONDecoder().decode(Choices.self, from: data), saved.day == today
      {
        return saved
      }
      return Choices(day: today)
    }
    set { defaults.set(try? JSONEncoder().encode(newValue), forKey: Self.choicesKey) }
  }

  /// 오늘 카드의 활동을 바로 띄운다(30분 전 규칙과 상관없이). 끈 기록은 지운다
  func pin(_ activityID: String) async {
    var current = choices
    current.stopped.removeAll { $0 == activityID }
    if !current.started.contains(activityID) { current.started.append(activityID) }
    choices = current
    await sync(cards)
  }

  /// 띄운 것을 끈다. 그날 자동 시작이 다시 띄우지 않는다
  func unpin(_ activityID: String) async {
    var current = choices
    current.started.removeAll { $0 == activityID }
    if !current.stopped.contains(activityID) { current.stopped.append(activityID) }
    choices = current
    await sync(cards)
  }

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
    /// 시작을 예약만 해 둔 것(아직 화면에 없다)
    let isPending: Bool
  }

  private typealias LiveActivity = ActivityKit.Activity<TodayActivityAttributes>
  private typealias Content = ActivityContent<TodayActivityAttributes.ContentState>

  /// 오늘 카드에 맞춰 띄우기 · 고치기 · 끝내기를 한다. 몇 번 불러도 같은 결과다
  func sync(_ cards: [TodayTimetableCard], now: Date = .now) async {
    self.cards = cards
    timer?.cancel()
    timer = nil
    isEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
    let plans = Self.plans(from: cards)
    let chosen = choices
    // 자동 대상(끈 활동은 뺀다)과 사용자가 띄운 활동(끝나지 않은 것)
    let target = Self.target(
      in: plans.filter { !chosen.stopped.contains($0.attributes.activityID) }, now: now)
    let pinned = plans.filter {
      chosen.started.contains($0.attributes.activityID)
        && $0.state.snapshot(at: now).phase != .ended
    }
    var wanted = pinned
    if let target,
      !wanted.contains(where: { $0.attributes.activityID == target.attributes.activityID })
    {
      wanted.insert(target, at: 0)
    }
    // 한 활동은 한 번에 조각 하나만(앞선 조각)
    var seenIDs = Set<String>()
    wanted = wanted.filter { seenIDs.insert($0.attributes.activityID).inserted }
    let wantedIDs = Set(wanted.map(\.attributes.activityID))
    let running = LiveActivity.activities.compactMap { activity -> Running? in
      switch activity.activityState {
      case .active, .stale, .pending:
        Running(
          id: activity.id, activityID: activity.attributes.activityID,
          state: activity.content.state, staleDate: activity.content.staleDate,
          isPending: activity.activityState == .pending)
      default: nil
      }
    }
    for activity in running where !wantedIDs.contains(activity.activityID) {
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
    var nextChanges: [Date] = []
    for plan in wanted {
      let staleDate = plan.state.snapshot(at: now).nextChange
      let content = Content(state: plan.state, staleDate: staleDate)
      let isPinned = chosen.started.contains(plan.attributes.activityID)
      var same = running.filter { $0.activityID == plan.attributes.activityID }
      if isPinned, same.contains(where: \.isPending) {
        // 30분 전으로 예약해 둔 것은 지우고 지금 바로 띄운다
        for pending in same where pending.isPending {
          await Self.end(pending.id, content: nil, policy: .immediate)
        }
        same.removeAll(where: \.isPending)
      }
      if let existing = same.first, existing.state.start != plan.state.start {
        // 앞 조각이 떠 있다(그 조각은 끝났고 이 조각은 아직): 빈 시간에는 내려 두고 이 조각을 30분 전에 다시 띄운다
        for old in same { await Self.end(old.id, content: nil, policy: .immediate) }
        same = []
      }
      if let existing = same.first {
        // 같은 활동이 둘 떠 있으면(앞선 실행이 겹쳤을 때) 하나만 남긴다
        for extra in same.dropFirst() {
          await Self.end(extra.id, content: nil, policy: .immediate)
        }
        if existing.state != content.state || existing.staleDate != staleDate {
          await Self.update(existing.id, content: content)
        }
      } else {
        start(plan, content: content, now: now, immediately: isPinned)
      }
      nextChanges += [staleDate, plan.state.end].compactMap { $0 }
    }
    refreshShown()
    #if DEBUG
      // `DEARBY_FIXTURE_LIVECARD`(어떤 값이든): 시뮬레이터에서 홈의 Live 카드와 알약 토글을 보도록, 라이브 액티비티가 뜬 것으로 친다
      // (자동 대상은 30분 전부터, 알약으로 띄운 것은 바로. 끄면 내려간다)
      if DebugFixtures.isOn, DebugFixtures.value("LIVECARD") != nil {
        isEnabled = true
        shownIDs = Set(
          wanted.filter {
            chosen.started.contains($0.attributes.activityID)
              || ($0.state.start ?? .distantFuture).addingTimeInterval(-Self.lead) <= now
          }.map(\.attributes.activityID))
      }
    #endif
    scheduleNextSync(after: nextChanges.min(), now: now)
  }

  /// 떠 있는 활동 id를 다시 읽는다(잠금 화면에서 사용자가 지운 것도 따라간다)
  private func refreshShown() {
    shownIDs = Set(
      LiveActivity.activities.compactMap { activity in
        switch activity.activityState {
        case .active, .stale: activity.attributes.activityID
        default: nil
        }
      })
  }

  private nonisolated static func end(
    _ id: String, content: Content?, policy: ActivityUIDismissalPolicy
  ) async {
    await LiveActivity.activities.first { $0.id == id }?.end(content, dismissalPolicy: policy)
  }

  private nonisolated static func update(_ id: String, content: Content) async {
    await LiveActivity.activities.first { $0.id == id }?.update(content)
  }

  /// `immediately`: 사용자가 눌러 띄우는 것이라 30분 전 규칙과 상관없이 바로 띄운다
  private func start(_ plan: Plan, content: Content, now: Date, immediately: Bool = false) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      if !immediately, let first = plan.state.start, first.addingTimeInterval(-Self.lead) > now {
        // 30분 전보다 일찍 열렸다: 그때 뜨도록 예약한다. 예약한 시작은 알림으로 한 번 알린다
        let next = plan.state.items.first
        _ = try LiveActivity.request(
          attributes: plan.attributes, content: content, pushType: nil, style: .standard,
          alertConfiguration: AlertConfiguration(
            title: LocalizedStringResource(stringLiteral: plan.attributes.activityName),
            body: LocalizedStringResource(
              stringLiteral: ["30분 뒤 시작해요", next?.displayTitle].compactMap { $0 }.joined(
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
    return order.flatMap { id -> [Plan] in
      guard let list = items[id], !list.isEmpty, let name = names[id] else { return [] }
      // 8시간을 넘는 날은 30분 이상 빈 시간에서 끊어 조각마다 따로 띄운다
      return Self.segments(of: list).map { segment in
        Plan(
          attributes: TodayActivityAttributes(activityID: id, activityName: name),
          state: .init(items: segment))
      }
    }
  }

  /// 한 활동의 하루를 8시간 이하 조각으로 나눈다: 8시간을 넘으면 그 안에서 뒤에 30분 이상 빈 시간이 오는 마지막 항목 끝에서 끊는다(빈 시간이 없으면 8시간 선에서)
  static func segments(of items: [TodayActivityItem]) -> [[TodayActivityItem]] {
    var result: [[TodayActivityItem]] = []
    var rest = items.sorted { $0.start < $1.start }
    while let first = rest.first {
      var cut = rest.count
      if let last = rest.last, last.end.timeIntervalSince(first.start) > maxSpan {
        var best: Int?
        for index in 0..<(rest.count - 1)
        where rest[index].end.timeIntervalSince(first.start) <= maxSpan {
          if rest[index + 1].start.timeIntervalSince(rest[index].end) >= minGap { best = index + 1 }
        }
        cut =
          best
          ?? max(
            1, rest.firstIndex { $0.end.timeIntervalSince(first.start) > maxSpan } ?? rest.count)
      }
      result.append(Array(rest[..<cut]))
      rest = Array(rest[cut...])
    }
    return result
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
