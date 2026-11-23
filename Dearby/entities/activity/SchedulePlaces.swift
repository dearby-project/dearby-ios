import Foundation

/// 일정(회차)마다 다른 장소(계약 02 "장소와 온라인"): 일정 줄의 장소 이름 · 일정 상세 시트 · 활동 장소 칸의 장소 목록이 함께 쓴다.
/// 물려받기는 서버가 해 주지 않아 클라이언트가 한다(서버 캘린더 내보내기와 같은 규칙):
/// `회차 장소 = 회차 장소 ?? 일정 장소 ?? (회차 · 일정에 접속 링크가 없을 때만) 활동 장소`

/// 일정 상세 시트의 재료: 일정(또는 반복 일정의 한 회차) 하나와 그 장소
nonisolated struct ScheduleStop: Hashable, Identifiable, Sendable {
  let id: String
  let title: String
  /// 날짜 · 시각 글(`11월 18일 (수) 10:00 ~ 12:00`, 반복 일정은 `매주 월 10:00`). 모르면 nil
  let when: String?
  /// 오프라인 장소(물려받은 것 포함). 온라인뿐이면 nil
  let place: ActivityPlace?
  /// 접속 링크(볼 수 있는 사람에게만 서버가 실어 준다)
  let onlineUrl: String?
  /// 온라인으로도 열리는지
  var isOnline: Bool { onlineUrl != nil }
}

/// 같은 장소에서 열리는 일정들(활동 장소 칸의 장소 목록 한 줄)
nonisolated struct SchedulePlaceGroup: Hashable, Identifiable, Sendable {
  let id: String
  let place: ActivityPlace
  /// 일정 수(일정 단위로 세고, 장소가 바뀐 회차는 그 회차의 장소 쪽에 1을 더한다. 반복 일정 자체는 1개)
  var count: Int { stops.count }
  var stops: [ScheduleStop]
}

nonisolated enum SchedulePlaces {
  // MARK: 이름

  /// 일정 줄에 보일 장소 이름: 이름, 없으면 짧은 꼴, 없으면 주소
  static func name(_ place: ActivityPlace?) -> String? {
    ActivityLabels.nonEmpty(place?.name) ?? ActivityLabels.nonEmpty(place?.short)
      ?? ActivityLabels.nonEmpty(place?.address)
  }

  /// 쓸 수 있는 장소(이름 · 짧은 꼴 · 주소 가운데 하나라도 있는 것). 비어 있으면 nil
  static func usable(_ place: ActivityPlace?) -> ActivityPlace? {
    name(place) == nil ? nil : place
  }

  /// 같은 장소 묶음의 열쇠: 이름 + 주소(공백을 다듬어)
  static func key(_ place: ActivityPlace) -> String {
    "\(ActivityLabels.nonEmpty(place.name) ?? "")\n\(ActivityLabels.nonEmpty(place.address) ?? "")"
  }

  // MARK: 물려받기

  /// 회차(또는 일정)의 장소와 접속 링크. 바꾸지 않은 칸은 nil이라 일정의 값을 쓰고, 일정에도 장소가 없으면
  /// (회차 · 일정에 접속 링크가 없을 때만) 활동의 장소를 쓴다
  static func resolve(
    place: ActivityPlace?, onlineUrl: String?, schedule: ActivitySchedule,
    activityPlace: ActivityPlace?
  ) -> (place: ActivityPlace?, onlineUrl: String?) {
    let url = ActivityLabels.nonEmpty(onlineUrl) ?? ActivityLabels.nonEmpty(schedule.onlineUrl)
    let resolved =
      usable(place) ?? usable(schedule.place) ?? (url == nil ? usable(activityPlace) : nil)
    return (resolved, url)
  }

  // MARK: 상세 시트의 재료

  /// 일정 하나(반복 일정이면 규칙 그대로)
  static func stop(
    _ schedule: ActivitySchedule, activityPlace: ActivityPlace?, today: CalendarDay
  ) -> ScheduleStop {
    let resolved = resolve(
      place: nil, onlineUrl: nil, schedule: schedule, activityPlace: activityPlace)
    let when =
      schedule.repeat != nil
      ? ActivityTimelineLabels.repeatText(schedule)
      : ActivityLabels.scheduleWhen(schedule, today: today)
    return ScheduleStop(
      id: schedule.id, title: schedule.title, when: when, place: resolved.place,
      onlineUrl: resolved.onlineUrl)
  }

  /// 반복 일정의 서버가 펼친 회차 하나
  static func stop(
    _ schedule: ActivitySchedule, occurrence: ScheduleOccurrence, activityPlace: ActivityPlace?,
    today: CalendarDay
  ) -> ScheduleStop {
    let resolved = resolve(
      place: occurrence.place, onlineUrl: occurrence.onlineUrl, schedule: schedule,
      activityPlace: activityPlace)
    return ScheduleStop(
      id: "\(schedule.id)-\(occurrence.from.day.isoDate)",
      title: ActivityLabels.nonEmpty(occurrence.title) ?? schedule.title,
      when: ActivityLabels.rangeText(from: occurrence.from, to: occurrence.to, today: today),
      place: resolved.place, onlineUrl: resolved.onlineUrl)
  }

  /// 반복 일정에서 "이 일정만" 고친 회차(취소가 아닌 것)
  static func stop(
    _ schedule: ActivitySchedule, exception: ScheduleException, activityPlace: ActivityPlace?,
    today: CalendarDay
  ) -> ScheduleStop {
    let resolved = resolve(
      place: exception.place, onlineUrl: exception.onlineUrl, schedule: schedule,
      activityPlace: activityPlace)
    return ScheduleStop(
      id: "\(schedule.id)-x-\(exception.date.isoDate)",
      title: ActivityLabels.nonEmpty(exception.title) ?? schedule.title,
      when: ActivityTimelineLabels.join([
        exception.date.text(.parenthesized, today: today),
        ScheduleChangeLabels.timeText(exception, schedule: schedule),
      ]).nilIfBlank,
      place: resolved.place, onlineUrl: resolved.onlineUrl)
  }

  /// 서버 회차 밖에서 앱이 규칙으로 펼친 날 하나
  static func stop(
    _ schedule: ActivitySchedule, day: CalendarDay, activityPlace: ActivityPlace?,
    today: CalendarDay
  ) -> ScheduleStop {
    let resolved = resolve(
      place: nil, onlineUrl: nil, schedule: schedule, activityPlace: activityPlace)
    return ScheduleStop(
      id: "\(schedule.id)-\(day.isoDate)", title: schedule.title,
      when: ActivityTimelineLabels.join([
        day.text(.parenthesized, today: today),
        ScheduleChangeLabels.timeText(nil, schedule: schedule),
      ]).nilIfBlank,
      place: resolved.place, onlineUrl: resolved.onlineUrl)
  }

  // MARK: 줄의 글

  /// 일정 줄에 붙일 장소 조각: 장소 이름(없으면 생략), 온라인이면 `온라인`. 둘 다 없으면 빈 목록
  static func lineParts(_ stop: ScheduleStop) -> [String] {
    [name(stop.place), stop.isOnline && name(stop.place) != "온라인" ? "온라인" : nil]
      .compactMap(\.self)
  }

  // MARK: 장소 묶음

  /// 장소가 바뀐 회차: 날짜 → 그 회차의 장소(취소한 회차는 뺀다). 서버가 펼친 회차(`occurrences`)와 회차 예외(`exceptions`)를 날짜로 맞춘다
  private static func movedStops(
    _ schedule: ActivitySchedule, base: ActivityPlace?, activityPlace: ActivityPlace?,
    today: CalendarDay
  ) -> [ScheduleStop] {
    guard schedule.repeat != nil else { return [] }
    let cancelled = Set(schedule.exceptions.filter(\.cancelled).map(\.date))
    var seen: Set<CalendarDay> = []
    var stops: [ScheduleStop] = []
    func moved(_ stop: ScheduleStop, day: CalendarDay) {
      guard !cancelled.contains(day), seen.insert(day).inserted,
        let place = stop.place, base.map({ key($0) != key(place) }) ?? true
      else { return }
      stops.append(stop)
    }
    for occurrence in schedule.occurrences ?? [] where usable(occurrence.place) != nil {
      moved(
        stop(schedule, occurrence: occurrence, activityPlace: activityPlace, today: today),
        day: occurrence.from.day)
    }
    for exception in schedule.exceptions
    where !exception.cancelled && usable(exception.place) != nil {
      moved(
        stop(schedule, exception: exception, activityPlace: activityPlace, today: today),
        day: exception.date)
    }
    return stops
  }

  /// 일정들의 실제 장소를 같은 장소끼리 묶은 목록(온라인뿐인 일정은 뺀다). 일정 수 많은 순, 같으면 처음 나온 순
  static func groups(
    _ schedules: [ActivitySchedule], activityPlace: ActivityPlace?, today: CalendarDay
  ) -> [SchedulePlaceGroup] {
    var order: [String] = []
    var byKey: [String: SchedulePlaceGroup] = [:]
    func add(_ stop: ScheduleStop) {
      guard let place = stop.place else { return }
      let id = key(place)
      if byKey[id] == nil {
        order.append(id)
        byKey[id] = SchedulePlaceGroup(id: id, place: place, stops: [])
      }
      byKey[id]?.stops.append(stop)
    }
    for schedule in schedules {
      let base = stop(schedule, activityPlace: activityPlace, today: today)
      add(base)
      for moved in movedStops(
        schedule, base: base.place, activityPlace: activityPlace, today: today)
      {
        add(moved)
      }
    }
    return order.enumerated()
      .sorted {
        let lhs = byKey[$0.element]?.count ?? 0
        let rhs = byKey[$1.element]?.count ?? 0
        return lhs != rhs ? lhs > rhs : $0.offset < $1.offset
      }
      .compactMap { byKey[$0.element] }
  }

  /// 일정마다 장소가 다른지: 서로 다른 실제 장소가 둘 이상
  static func varies(
    _ schedules: [ActivitySchedule], activityPlace: ActivityPlace?, today: CalendarDay
  ) -> Bool {
    groups(schedules, activityPlace: activityPlace, today: today).count >= 2
  }
}

extension String {
  nonisolated fileprivate var nilIfBlank: String? { isEmpty ? nil : self }
}
