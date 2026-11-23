import DearbyCore
import Foundation

/// 목록 행과 상세 머리의 글(시안 ① 행 규칙, ③④ 상세 머리). 모두 서울 달력 기준이다
nonisolated enum ActivityLabels {
  // MARK: 목록 행

  /// 날짜 소제목 아래 목록(홈 · 전체 목록 · 프로그램 화면)의 일정 줄. 글자는 공용 코어의 `feedLine`이 정한다:
  /// 모집 중은 `모집` · `17:00 마감`(시각을 모르면 23:59), 모집 예정은 `모집` · `00:00 시작`, 모집이 끝났으면 `활동 종료`(활동 기간의 끝이 어제까지)나 `모집 마감`.
  /// 마감 · 시작을 모르면 줄이 없다. 화면은 `label` · `value`를 받은 그대로 놓는다
  static func rowFeedLine(_ activity: ActivitySummary, now: Date = .now) -> ScheduleLine? {
    guard let status = activity.recruitmentStatus.core else { return nil }
    return DearbyCore.feedLine(
      status: status, from: activity.recruitment.from?.core, to: activity.recruitment.to?.core,
      periodEnd: activity.period.to?.day.core, now: Int64(now.timeIntervalSince1970))
  }

  /// 날짜 소제목이 없는 목록(발견 · 검색 결과)의 일정 줄. 글자는 공용 코어의 `discoverLine`이 정한다:
  /// `모집 마감` · `D-3`, `모집 시작` · `12월 1일 (화)` · `D-15`, 24시간 이하는 `4시간 19분 후`, 마감 · 시작을 모르면 `모집 중` · `모집 예정`,
  /// 모집이 끝났으면 `활동 종료`나 `모집 마감`. 화면은 `label` · `value` · `remaining`을 받은 그대로 놓는다
  static func rowDiscoverLine(_ activity: ActivitySummary, now: Date = .now) -> ScheduleLine? {
    guard let status = activity.recruitmentStatus.core else { return nil }
    return DearbyCore.discoverLine(
      status: status, from: activity.recruitment.from?.core, to: activity.recruitment.to?.core,
      periodEnd: activity.period.to?.day.core, now: Int64(now.timeIntervalSince1970))
  }

  /// 발견 목록의 지난 시리즈 줄(대표 회차가 모집 마감): 마감일(D-n) 대신 "지난 기수"와 가장 최근 기수의 활동 기간(계약 02 "한 줄의 단위").
  /// 기간을 모르면 값 없이 라벨만 쓴다
  static func pastSeriesLine(_ activity: ActivitySummary, today: CalendarDay = .today()) -> (
    value: String, spoken: String
  ) {
    let period = headPeriod(activity.period, today: today) ?? ""
    return (period, period.isEmpty ? "지난 기수" : "지난 기수, \(period)")
  }

  /// 행의 장소 줄. 장소를 덮어쓰는 구분 항목이 있으면 `캠퍼스별로 달라요`(묶음이 여럿이면 `캠퍼스·트랙별로 달라요`),
  /// 없으면 활동의 짧은 장소(없으면 장소 이름, 주소)
  static func rowPlace(_ activity: ActivitySummary) -> String? {
    let varying = ActivityChoices.groupsChangingPlace(activity)
    if !varying.isEmpty {
      return varying.joined(separator: "·") + "별로 달라요"
    }
    return placeLine(activity.place)
  }

  /// 장소 한 줄: 짧은 꼴, 없으면 이름, 없으면 주소
  static func placeLine(_ place: ActivityPlace?) -> String? {
    nonEmpty(place?.short) ?? nonEmpty(place?.name) ?? nonEmpty(place?.address)
  }

  /// 행의 구분 줄: 묶음마다 한 줄(이름 굵게 + 항목 이름). 항목이 없는 묶음은 줄을 만들지 않는다
  static func rowTrackLines(_ activity: ActivitySummary) -> [TrackLine] {
    activity.trackGroups.compactMap { group in
      guard !group.tracks.isEmpty else { return nil }
      return TrackLine(
        id: group.id, symbol: trackSymbol(group.icon), name: group.name,
        values: group.tracks.map(\.name).joined(separator: " · "))
    }
  }

  struct TrackLine: Hashable, Identifiable, Sendable {
    let id: String
    let symbol: String
    let name: String
    let values: String
  }

  /// 묶음 아이콘 키 → SF Symbol. 없거나 모르는 값은 `FORK`(갈림길)
  static func trackSymbol(_ icon: String?) -> String {
    switch icon {
    case "LAYERS": "square.3.layers.3d"
    case "BRIEFCASE": "briefcase"
    case "PIN": "mappin"
    case "SCHOOL": "graduationcap"
    case "BOOK": "book"
    default: "arrow.triangle.branch"
    }
  }

  /// 행 하나를 화면 읽기로 읽는 글: 제목 → 일정 줄(코어의 `spoken`) → 장소 → 구분 → 조직 · 프로그램 → 종류.
  /// 모집이 끝난 활동의 줄(`활동 종료` · `모집 마감`)이면 장소와 구분은 읽지 않는다(화면에도 없다)
  static func rowSpoken(
    _ activity: ActivitySummary, line: ScheduleLine?, pastSeries: String? = nil
  ) -> String {
    var parts = [activity.name]
    if let pastSeries { parts.append(pastSeries) }
    if let line { parts.append(line.spoken) }
    if showsPlace(with: line) {
      if let place = rowPlace(activity) { parts.append("장소 \(place)") }
      parts += rowTrackLines(activity).map { "\($0.name) \($0.values)" }
    }
    parts.append(hostLine(activity.program))
    if let kind = ProgramKind.label(for: activity.program.kind) { parts.append(kind) }
    return parts.joined(separator: ", ")
  }

  /// 모집 중 · 모집 예정인 줄에만 장소 · 구분 줄이 따라온다(지난 활동 행은 일정 줄만 둔다, 시안 ⑥)
  static func showsPlace(with line: ScheduleLine?) -> Bool {
    switch line?.kind {
    case .ended, .closed: false
    default: true
    }
  }

  /// `조직 · 프로그램`(주최 이름이 없으면 프로그램 이름만)
  static func hostLine(_ program: Program) -> String {
    program.hostName.map { "\($0) · \(program.name)" } ?? program.name
  }

  // MARK: 날짜 소제목으로 묶기

  struct DayGroup: Identifiable, Sendable {
    /// 소제목 날짜. 기준 날짜가 없는 활동은 소제목 없는 묶음(nil)
    let day: CalendarDay?
    var items: [ActivitySummary]

    var id: String { day?.isoDate ?? "none" }
  }

  /// 서버 순서를 지키며 같은 날짜끼리 한 묶음으로 모은다: 열린 활동은 마감 날짜, 모집 예정은 시작 날짜.
  /// 쪽 사이에 활동이 옮겨 같은 날짜가 떨어져 와도 한 묶음이 되도록 이어 받은 전체 목록으로 묶는다
  static func groupByDay(_ items: [ActivitySummary], status: RecruitmentStatus) -> [DayGroup] {
    groupByDay(items) { (status == .upcoming ? $0.recruitment.from : $0.recruitment.to)?.day }
  }

  /// 지난 활동은 서버가 정한 기준일(`pastBasis`)로 묶는다. 기준일이 없는 활동은 서버가 끝에 두므로 소제목 없는 묶음이 된다
  static func groupByPastDay(_ items: [ActivitySummary]) -> [DayGroup] {
    groupByDay(items) { pastBasis($0)?.day }
  }

  private static func groupByDay(
    _ items: [ActivitySummary], day dayOf: (ActivitySummary) -> CalendarDay?
  ) -> [DayGroup] {
    var groups: [DayGroup] = []
    var indexByDay: [CalendarDay?: Int] = [:]
    for item in items {
      let day = dayOf(item)
      if let index = indexByDay[day] {
        groups[index].items.append(item)
      } else {
        indexByDay[day] = groups.count
        groups.append(DayGroup(day: day, items: [item]))
      }
    }
    return groups
  }

  // MARK: 지난 활동 묶음

  /// 지난 활동의 기준일(서버 activity.md "지난 활동 묶음"): 기본 활동 기간의 끝, 없으면 시작, 그다음 모집 마감, 모집 시작의 날짜.
  /// `isActivityEnd`는 그 날짜가 활동 기간의 끝일 때만 true다
  static func pastBasis(_ activity: ActivitySummary) -> (day: CalendarDay, isActivityEnd: Bool)? {
    if let day = activity.period.to?.day { return (day, true) }
    if let day = activity.period.from?.day ?? activity.recruitment.to?.day
      ?? activity.recruitment.from?.day
    {
      return (day, false)
    }
    return nil
  }

  // MARK: 상세 머리

  /// 모집 줄의 값(라벨 `모집`은 따로): 마감만 알면 `11월 9일 (월) 17:00 마감`, 시작만 알면 `… 00:00 시작`,
  /// 양쪽을 알면 `10월 14일 (수) ~ 11월 8일 (일) 23:59`. 시각이 없는 마감은 23:59, 시작은 00:00으로 채워 보인다
  static func recruitmentText(_ recruitment: ActivityRange, today: CalendarDay) -> String? {
    func date(_ moment: ActivityMoment) -> String { moment.day.text(.parenthesized, today: today) }
    switch (recruitment.from, recruitment.to) {
    case (nil, nil): return nil
    case (let from?, nil): return "\(date(from)) \((from.time ?? .startOfDay).text) 시작"
    case (nil, let to?): return "\(date(to)) \((to.time ?? .endOfDay).text) 마감"
    case (let from?, let to?):
      return "\(date(from)) ~ \(date(to)) \((to.time ?? .endOfDay).text)"
    }
  }

  /// 활동 기간 줄의 값. 끝만 알면 `종료`, 시작만 알면 `시작`
  static func headPeriod(_ period: ActivityRange, today: CalendarDay) -> String? {
    switch (period.from, period.to) {
    case (nil, nil): nil
    case (let from?, nil): "\(momentText(from, today: today)) 시작"
    case (nil, let to?): "\(momentText(to, today: today)) 종료"
    case (let from?, let to?): rangeText(from: from, to: to, today: today)
    }
  }

  /// `11월 9일 (월) 17:00`. 시각을 모르면 날짜만
  static func momentText(_ moment: ActivityMoment, today: CalendarDay) -> String {
    let date = moment.day.text(.parenthesized, today: today)
    return moment.time.map { "\(date) \($0.text)" } ?? date
  }

  /// `A ~ B`. 같은 날이고 시각이 둘 다 있으면 `11월 9일 (월) 14:00 ~ 16:00`, 같은 날 시각이 없으면 날짜 하나
  static func rangeText(from: ActivityMoment, to: ActivityMoment?, today: CalendarDay) -> String {
    guard let to else { return momentText(from, today: today) }
    if from.day == to.day {
      switch (from.time, to.time) {
      case (nil, nil): return momentText(from, today: today)
      case (let start?, let end?):
        return "\(from.day.text(.parenthesized, today: today)) \(start.text) ~ \(end.text)"
      case (let start?, nil):
        return "\(from.day.text(.parenthesized, today: today)) \(start.text)"
      case (nil, let end?):
        return "\(from.day.text(.parenthesized, today: today)) ~ \(end.text)"
      }
    }
    return "\(momentText(from, today: today)) ~ \(momentText(to, today: today))"
  }

  /// 일정 한 줄의 날짜 자리 글: 글자 날짜(`12월 중`)가 있으면 그것, 없으면 날짜와 시각. 둘 다 없으면 nil
  static func scheduleWhen(_ schedule: ActivitySchedule, today: CalendarDay) -> String? {
    if let label = nonEmpty(schedule.dateLabel) { return label }
    guard let from = schedule.from else { return nil }
    return rangeText(from: from, to: schedule.to, today: today)
  }

  /// 일정 한 줄의 장소 꼬리(시안 ③-g `면접 12월 1일 (화) 10:00 · 서울 캠퍼스`): 일정의 장소 한 줄(`placeLine`)과,
  /// 온라인이면(링크를 볼 수 없어도) `온라인`(장소 한 줄이 이미 `온라인`이면 한 번만). 둘 다 없으면 활동의 장소를 따르므로 붙이지 않는다
  /// (웹 · Android와 같은 순서)
  static func schedulePlace(_ schedule: ActivitySchedule) -> [String] {
    let place = placeLine(schedule.place)
    let online = !schedule.online || place == "온라인" ? nil : "온라인"
    return [place, online].compactMap(\.self)
  }

  /// 모집 기간 점의 제목과 글. 양쪽을 알면 `모집`, 마감만 알면 `모집 마감`, 시작만 알면 `모집 시작`
  static func recruitmentPoint(_ recruitment: ActivityRange, today: CalendarDay)
    -> (title: String, when: String)?
  {
    guard let when = recruitmentText(recruitment, today: today) else { return nil }
    switch (recruitment.from, recruitment.to) {
    case (_?, nil): return ("모집 시작", when)
    case (nil, _?): return ("모집 마감", when)
    default: return ("모집", when)
    }
  }

  // MARK: 남은 시간

  /// 상세 머리 캡슐의 남은 시간. 글자는 공용 코어의 `discoverLine`이 정한다(`remaining`: `D-6` · `4시간 19분 후` · `35분 후` · `0분 후`,
  /// `spoken`: `모집 마감, 마감까지 6일`). 기준은 모집 중이 마감(시각을 모르면 23:59), 모집 예정이 시작(00:00)이고 지났거나 모집이 끝났으면 nil
  static func headCountdown(status: RecruitmentStatus, recruitment: ActivityRange, now: Date)
    -> (text: String, spoken: String)?
  {
    guard status == .open || status == .upcoming, let core = status.core,
      let line = DearbyCore.discoverLine(
        status: core, from: recruitment.from?.core, to: recruitment.to?.core, periodEnd: nil,
        now: Int64(now.timeIntervalSince1970)),
      let remaining = line.remaining
    else { return nil }
    return (DayCount.limited(remaining), line.spoken)
  }

  /// 남은 시간 캡슐의 `무엇`(DayCount `D-3 · 마감`): 모집 예정은 `모집 시작`, 아니면 `마감`
  static func headCountdownWhat(_ status: RecruitmentStatus) -> String {
    status == .upcoming ? "모집 시작" : "마감"
  }

  /// 상태 배지 글. 모집이 끝났거나 모르는 값이면 nil(머리의 `모집 … 마감` 줄이 말해 준다)
  static func statusBadge(_ status: RecruitmentStatus) -> String? {
    switch status {
    case .open: "모집 중"
    case .upcoming: "모집 예정"
    default: nil
    }
  }

  /// 맞춤 대기열 카드의 모집 상태 글: `모집 중` · `모집 예정` · `모집 마감`. 마감인데 활동 기간이 이미 끝났으면 `끝남`.
  /// 모르는 값이면 nil
  static func queueStatusText(
    _ status: RecruitmentStatus, period: ActivityRange, today: CalendarDay
  )
    -> String?
  {
    if let badge = statusBadge(status) { return badge }
    guard status == .closed else { return nil }
    if let end = period.to?.day, today.days(until: end) < 0 { return "끝남" }
    return "모집 마감"
  }

  static func nonEmpty(_ text: String?) -> String? {
    guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
      return nil
    }
    return text
  }
}
