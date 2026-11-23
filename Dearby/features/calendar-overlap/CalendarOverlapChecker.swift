import EventKit
import Foundation

/// "내 캘린더와 겹치는지 보기"를 실제로 하는 쪽(계약 02 "내 캘린더와 겹치는지 보기"). 규칙은 `CalendarOverlap`(순수 함수)이고 여기는 EventKit과 이어 주기만 한다.
/// * 권한은 단추를 누른 뒤에만 묻는다(`requestFullAccessToEvents`). 비교할 회차가 없으면 권한도 묻지 않는다.
///   거절 · 제한 · 추가만 허용이면 읽지 못하므로 `blocked`를 돌려주고 화면이 설정에서 켜는 방법을 안내한다
/// * 기기 일정은 비교하는 동안 메모리에만 두고 서버로 보내지 않으며 저장하지 않는다(결과도 화면이 닫히면 사라진다)
/// * 읽는 기간은 회차의 가장 이른 시작부터 가장 늦은 끝까지다. EventKit은 한 번에 4년까지만 읽으므로 그보다 길면 앞의 4년만 본다
enum CalendarOverlapChecker {
  enum Blocked: Hashable, Sendable {
    /// 거절했거나 아직 허용하지 않았다
    case denied
    /// 스크린 타임 등으로 이 기기에서 막혀 있다
    case restricted
    /// 일정을 더하기만 허용해 읽을 수 없다
    case writeOnly
  }

  enum Outcome: Sendable {
    case report(CalendarOverlap.Report)
    case blocked(Blocked)
    /// 갈리는 구분(트랙)을 고르지 않아 서버가 날짜를 주지 않았다
    case datesHidden
    /// 활동 일정을 받지 못했다
    case loadFailed
  }

  /// 활동의 일정(일정 카드가 이미 받은 것이거나 화면이 받아 온 것)과 기기 캘린더를 비교한다
  @MainActor
  static func check(_ input: CalendarOverlap.Input?) async -> Outcome {
    guard let input else { return .loadFailed }
    if input.datesHidden { return .datesHidden }
    let slots = CalendarOverlap.slots(input)
    if slots.isEmpty {
      return .report(CalendarOverlap.Report(total: 0, matches: [], days: []))
    }
    if let blocked = await requestAccess() { return .blocked(blocked) }
    let range = readRange(slots)
    let events = await Task.detached(priority: .userInitiated) {
      fetch(from: range.start, to: range.end)
    }.value
    return .report(CalendarOverlap.report(slots: slots, events: events, input: input))
  }

  /// 읽을 수 있으면 nil, 못 읽으면 그 까닭. 아직 묻지 않았으면 이때 시스템 권한창이 뜬다
  @MainActor
  private static func requestAccess() async -> Blocked? {
    switch EKEventStore.authorizationStatus(for: .event) {
    case .fullAccess:
      return nil
    case .restricted:
      return .restricted
    case .notDetermined, .writeOnly, .denied:
      // 거절한 뒤에는 시스템이 묻지 않고 바로 거절을 돌려준다. 추가만 허용했으면 전체 접근으로 올려 달라고 한 번 묻는다
      _ = try? await EKEventStore().requestFullAccessToEvents()
      switch EKEventStore.authorizationStatus(for: .event) {
      case .fullAccess: return nil
      case .restricted: return .restricted
      case .writeOnly: return .writeOnly
      default: return .denied
      }
    @unknown default:
      return .denied
    }
  }

  private static func readRange(_ slots: [CalendarOverlap.Slot]) -> (start: Date, end: Date) {
    let start = slots.map(\.start).min() ?? .now
    let end = slots.map(\.end).max() ?? start
    // EventKit의 한 번 읽기는 4년까지다
    let limit =
      CalendarDay.seoul.date(byAdding: .year, value: 4, to: start)?.addingTimeInterval(-86_400)
      ?? end
    return (start, min(end, limit))
  }

  /// 기기의 모든 캘린더에서 기간에 걸친 일정을 읽어 비교에 쓸 값만 옮긴다(EventKit 객체는 이 함수 밖으로 나가지 않는다)
  nonisolated private static func fetch(from start: Date, to end: Date) -> [CalendarOverlap
    .Personal]
  {
    let store = EKEventStore()
    let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
    return store.events(matching: predicate).map { event in
      CalendarOverlap.Personal(
        id: event.eventIdentifier.map { "\($0)-\(event.startDate.timeIntervalSince1970)" }
          ?? UUID().uuidString,
        title: event.title ?? "",
        start: event.startDate,
        end: event.endDate,
        isAllDay: event.isAllDay,
        isCancelled: event.status == .canceled,
        isDeclined: event.attendees?.contains {
          $0.isCurrentUser && $0.participantStatus == .declined
        } ?? false,
        isFree: event.availability == .free,
        url: event.url?.absoluteString,
        notes: event.notes,
        externalID: event.calendarItemExternalIdentifier)
    }
  }
}

/// 활동 시간표 화면처럼 활동의 일정을 따로 받아 와야 하는 곳의 재료. 활동 상세는 이미 받은 것으로 `CalendarOverlap.Input`을 직접 만든다
enum CalendarOverlapSource {
  /// 활동(이벤트인지)과 타임라인(내 구분으로 해석한 일정 · 기간)과 쉬는 날을 받는다. 활동 · 타임라인을 못 받으면 nil
  @MainActor
  static func load(activityID: String, using session: SessionStore) async -> CalendarOverlap.Input?
  {
    let detail = ActivityDetailStore(id: activityID)
    let timeline = ActivityTimelineStore(activityID: activityID)
    async let activity: Void = detail.load(using: session)
    async let progress: Void = timeline.load(using: session)
    async let days = ScheduleChangesStore.holidays(activityID: activityID, using: session)
    await activity
    await progress
    let holidays = await days ?? []
    guard case .loaded(let loaded) = detail.status, let timeline = timeline.timeline else {
      return nil
    }
    return CalendarOverlap.Input(
      activityID: activityID, isEvent: loaded.program.mode == "EVENT",
      schedules: timeline.schedules, period: timeline.period, holidays: holidays,
      datesHidden: timeline.datesHidden)
  }
}
