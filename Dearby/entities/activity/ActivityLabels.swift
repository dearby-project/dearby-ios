import Foundation

/// 목록 행과 상세 머리의 글(시안 ① 행 규칙, ③④ 상세 머리). 모두 서울 달력 기준이다
nonisolated enum ActivityLabels {
  // MARK: 목록 행

  /// 행의 첫 줄: 열린 활동은 `모집 17:00 마감`, 모집 예정은 `모집 00:00 시작`. 날짜는 소제목에 있어 시각만 쓴다.
  /// 서버는 모르는 시각을 채우지 않지만 화면은 시각 없는 마감을 23:59로, 시각 없는 시작을 00:00으로 보여 준다(표시 규칙)
  static func rowRecruitment(_ activity: ActivitySummary) -> String? {
    switch activity.recruitmentStatus {
    case .upcoming:
      guard let from = activity.recruitment.from else { return nil }
      return "모집 \((from.time ?? .startOfDay).text) 시작"
    default:
      guard let to = activity.recruitment.to else { return nil }
      return "모집 \((to.time ?? .endOfDay).text) 마감"
    }
  }

  /// 날짜 소제목이 없는 목록(발견 · 검색 결과)의 일정 줄(웹 `discoverRow`와 같은 규칙):
  /// 모집 중은 `모집 마감 D-3`(마감을 모르면 `모집 중`), 모집 예정은 `모집 시작 12월 1일 (화) D-15`(시작을 모르면 `모집 예정`).
  /// 남은 날은 서울 달력의 일수 차이고 24시간 이하는 `4시간 19분 후`(1시간 미만 `35분 후`)다. 시각을 모르는 마감은 23:59, 시작은 00:00으로 본다.
  /// 모집이 끝난 활동은 nil(지난 활동 줄을 쓴다)
  struct ScheduleLine: Hashable, Sendable {
    let label: String
    /// 모집 예정의 시작 날짜(`12월 1일 (화)`, 올해가 아니면 연도를 붙인다)
    var date: String?
    /// 남은 날 · 시간(`D-3`, `4시간 19분 후`)
    var remaining: String?
    /// 화면 읽기: `모집 마감 마감까지 3일`
    let spoken: String
  }

  static func rowSchedule(_ activity: ActivitySummary, now: Date = .now) -> ScheduleLine? {
    let status = activity.recruitmentStatus
    guard status == .open || status == .upcoming else { return nil }
    let left = countdown(status: status, recruitment: activity.recruitment, now: now)
    // 이미 시작한 모집 예정(늦은 응답)은 남은 날을 쓰지 않는다
    let remaining = left?.form == .started ? nil : left
    if status == .open {
      guard activity.recruitment.to != nil else {
        return ScheduleLine(label: "모집 중", spoken: "모집 중")
      }
      // 마감 분이 됐으면 웹처럼 `0분 후`다(상세 머리 캡슐의 `곧 마감`과 다르다)
      return ScheduleLine(
        label: "모집 마감", remaining: remaining?.form == .imminent ? "0분 후" : remaining?.text,
        spoken: ["모집 마감", remaining?.spoken].compactMap { $0 }.joined(separator: " "))
    }
    guard let from = activity.recruitment.from else {
      return ScheduleLine(label: "모집 예정", spoken: "모집 예정")
    }
    let date = from.day.text(.parenthesized, today: CalendarDay.today(now: now))
    return ScheduleLine(
      label: "모집 시작", date: date, remaining: remaining?.text,
      spoken: ["모집 시작", date, remaining?.spoken].compactMap { $0 }.joined(separator: " "))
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

  /// 행 하나를 화면 읽기로 읽는 글: 제목 → 모집 → 장소 → 구분 → 조직 · 프로그램 → 종류
  /// `schedule`을 주면 모집 줄 대신 그 일정 줄(남은 날)을 읽는다
  static func rowSpoken(_ activity: ActivitySummary, schedule: ScheduleLine? = nil) -> String {
    var parts = [activity.name]
    if let schedule {
      parts.append(schedule.spoken)
    } else if let recruitment = rowRecruitment(activity) {
      parts.append(recruitment)
    }
    if let place = rowPlace(activity) { parts.append("장소 \(place)") }
    parts += rowTrackLines(activity).map { "\($0.name) \($0.values)" }
    parts.append(hostLine(activity.program))
    if let kind = ProgramKind.label(for: activity.program.kind) { parts.append(kind) }
    return parts.joined(separator: ", ")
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

  /// 지난 활동 행의 `활동 종료` 줄. 기준일이 활동 기간의 끝이고 이미 지났을 때만 쓴다
  /// (서버 묶음에는 모집만 끝난 진행 중인 기수도 있어, 그런 활동에 종료라고 쓰지 않는다)
  static func pastEndLine(_ activity: ActivitySummary, today: CalendarDay) -> String? {
    guard let basis = pastBasis(activity), basis.isActivityEnd, basis.day.days(until: today) > 0
    else { return nil }
    return "활동 종료"
  }

  /// 지난 활동 행을 화면 읽기로 읽는 글: 제목 → 활동 종료 → 조직 · 프로그램 → 종류
  static func pastRowSpoken(_ activity: ActivitySummary, today: CalendarDay) -> String {
    var parts = [activity.name]
    if let end = pastEndLine(activity, today: today) { parts.append(end) }
    parts.append(hostLine(activity.program))
    if let kind = ProgramKind.label(for: activity.program.kind) { parts.append(kind) }
    return parts.joined(separator: ", ")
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
  /// 온라인 링크가 있으면 `온라인`(장소 한 줄이 이미 `온라인`이면 한 번만). 둘 다 없으면 활동의 장소를 따르므로 붙이지 않는다
  /// (웹 · Android와 같은 순서)
  static func schedulePlace(_ schedule: ActivitySchedule) -> [String] {
    let place = placeLine(schedule.place)
    let online = schedule.onlineUrl == nil || place == "온라인" ? nil : "온라인"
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

  /// 상세 머리 캡슐의 글. 기준 분은 열린 활동이 마감(시각이 없으면 23:59), 모집 예정이 시작(시각이 없으면 00:00)이다.
  /// 서버는 마감 분을 포함해 모집 중으로 보므로(17:00 마감은 17:00:59까지) 같은 분이면 `곧 마감`이다.
  /// 24시간 이하는 `4시간 19분 후`(1시간 미만 `35분 후`), 넘으면 서울 달력의 일수 차 `D-6`.
  /// 모집 예정이 이미 시작했으면(응답이 늦은 경우) `모집 시작`. 모집이 끝났으면 nil
  static func countdown(
    status: RecruitmentStatus, recruitment: ActivityRange, now: Date
  ) -> Countdown? {
    let moment: ActivityMoment?
    let time: ClockTime
    switch status {
    case .open:
      moment = recruitment.to
      time = recruitment.to?.time ?? .endOfDay
    case .upcoming:
      moment = recruitment.from
      time = recruitment.from?.time ?? .startOfDay
    default:
      return nil
    }
    guard let moment else { return nil }
    let target = Int(moment.day.date(at: time).timeIntervalSince1970) / 60
    let current = Int(now.timeIntervalSince1970) / 60
    let minutes = target - current
    let kind: Countdown.Kind = status == .open ? .deadline : .start
    if minutes <= 0 { return Countdown(kind: kind, form: status == .open ? .imminent : .started) }
    if minutes < 60 { return Countdown(kind: kind, form: .minutes(minutes)) }
    if minutes <= 24 * 60 {
      return Countdown(kind: kind, form: .hours(minutes / 60, minutes % 60))
    }
    let days = CalendarDay.today(now: now).days(until: moment.day)
    return Countdown(kind: kind, form: .days(max(days, 1)))
  }

  struct Countdown: Hashable, Sendable {
    enum Kind: Sendable { case deadline, start }
    enum Form: Hashable, Sendable {
      case days(Int)
      case hours(Int, Int)
      case minutes(Int)
      case imminent
      case started
    }

    let kind: Kind
    let form: Form

    /// 캡슐에 쓰는 글
    var text: String {
      switch form {
      case .days(let days): "D-\(days)"
      case .hours(let hours, let minutes):
        minutes == 0 ? "\(hours)시간 후" : "\(hours)시간 \(minutes)분 후"
      case .minutes(let minutes): "\(minutes)분 후"
      case .imminent: "곧 마감"
      case .started: "모집 시작"
      }
    }

    /// 화면 읽기: `D-6` 대신 `마감까지 6일`
    var spoken: String {
      let subject = kind == .deadline ? "마감" : "시작"
      switch form {
      case .days(let days): return "\(subject)까지 \(days)일"
      case .hours(let hours, let minutes):
        return minutes == 0 ? "\(subject)까지 \(hours)시간" : "\(subject)까지 \(hours)시간 \(minutes)분"
      case .minutes(let minutes): return "\(subject)까지 \(minutes)분"
      case .imminent: return "곧 마감"
      case .started: return "모집 시작"
      }
    }
  }

  /// 상태 배지 글. 모집이 끝났거나 모르는 값이면 nil(머리의 `모집 … 마감` 줄이 말해 준다)
  static func statusBadge(_ status: RecruitmentStatus) -> String? {
    switch status {
    case .open: "모집 중"
    case .upcoming: "모집 예정"
    default: nil
    }
  }

  static func nonEmpty(_ text: String?) -> String? {
    guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
      return nil
    }
    return text
  }
}
