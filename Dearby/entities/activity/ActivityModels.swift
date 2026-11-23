import Foundation

// 활동 응답 모델(서버 activity.md). 날짜는 서울 달력의 `yyyy-MM-dd`, 시각은 `HH:mm`이고 시각을 모르면 null이다.
// `Date`로 받으면 APIClient의 ISO 8601 해석이 실패하니 `CalendarDay` · `ClockTime`으로 직접 읽는다.
// 열거 값은 모르는 값에도 목록 전체가 깨지지 않게 받는다

/// 날짜와 시각. 서버가 모르는 시각을 채우지 않으므로 `time`이 nil일 수 있다
/// (마감을 23:59로, 시작을 00:00으로 보는 것은 화면의 표시 규칙)
nonisolated struct ActivityMoment: Decodable, Hashable, Sendable {
  let day: CalendarDay
  let time: ClockTime?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let date = try container.decode(String.self, forKey: .date)
    guard let day = CalendarDay(isoDate: date) else {
      throw DecodingError.dataCorruptedError(
        forKey: .date, in: container, debugDescription: "yyyy-MM-dd 날짜가 아닙니다: \(date)")
    }
    self.day = day
    if let text = try container.decodeIfPresent(String.self, forKey: .time) {
      guard let time = ClockTime(text: text) else {
        throw DecodingError.dataCorruptedError(
          forKey: .time, in: container, debugDescription: "HH:mm 시각이 아닙니다: \(text)")
      }
      self.time = time
    } else {
      time = nil
    }
  }

  private enum CodingKeys: String, CodingKey {
    case date, time
  }
}

/// 기간 `{from, to}`. 모르는 쪽이 nil이다(마감만 공지된 모집, 시작일만 정해진 활동)
nonisolated struct ActivityRange: Decodable, Hashable, Sendable {
  let from: ActivityMoment?
  let to: ActivityMoment?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    from = try container.decodeIfPresent(ActivityMoment.self, forKey: .from)
    to = try container.decodeIfPresent(ActivityMoment.self, forKey: .to)
  }

  private enum CodingKeys: String, CodingKey {
    case from, to
  }
}

/// 장소. 칸이 모두 선택이다. `short`는 목록 행의 장소 줄에 쓰는 짧은 꼴(`서울 관악구`)
nonisolated struct ActivityPlace: Decodable, Hashable, Sendable {
  let name: String?
  let address: String?
  let short: String?
  let lat: Double?
  let lng: Double?
}

/// 모집 상태(서버 activity.md "모집 상태"). 서버가 요청 시각의 서울 시각으로 정한다
nonisolated enum RecruitmentStatus: String, Hashable, Sendable {
  case open = "OPEN"
  case upcoming = "UPCOMING"
  case closed = "CLOSED"
  /// 서버가 값을 늘렸을 때
  case unknown = "UNKNOWN"
}

extension RecruitmentStatus: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = RecruitmentStatus(rawValue: text) ?? .unknown
  }
}

/// 일정의 묶음. 모르는 값은 활동 일정으로 그린다
nonisolated enum SchedulePhase: String, Hashable, Sendable {
  case selection = "SELECTION"
  case activity = "ACTIVITY"
}

extension SchedulePhase: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = SchedulePhase(rawValue: text) ?? .activity
  }
}

/// 선발 단계에서 사용자가 남길 수 있는 결과 선택지(홈과 상세는 그리지 않는다)
nonisolated struct ScheduleStatusOption: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  /// `PASSED` · `FAILED` · `OTHER`
  let kind: String
  let label: String
}

/// 일정 한 줄. 날짜가 정해지지 않았으면 `from`이 nil이고 `dateLabel`(`12월 중`)이 날짜 자리의 글이다.
/// `place` · `onlineUrl`이 둘 다 없으면 활동의 장소를 따른다(서버가 채우지 않는다).
/// `replaces` · `replacesScheduleId`는 구분 항목의 일정(기본 일정을 대신하는 일정)에만 있다
nonisolated struct ActivitySchedule: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let phase: SchedulePhase
  let title: String
  let from: ActivityMoment?
  let to: ActivityMoment?
  let dateLabel: String?
  let statusOptions: [ScheduleStatusOption]
  /// 오프라인 장소
  let place: ActivityPlace?
  /// 온라인 모임 주소(`https`). 볼 수 있는 사람(확정된 참가자 · 호스트, "모두에게 공개" 활동은 누구나)에게만 실린다(서버 #313)
  let onlineUrl: String?
  /// 온라인으로 하는지(접속 링크가 있는지). 링크를 볼 수 없어 `onlineUrl`이 nil이어도 서버의 `online`이 true면 true다.
  /// 옛 서버는 `online`이 없어 링크로 가른다
  let online: Bool
  /// 반복 규칙. 없으면 한 번이고 회차는 `from` · `to` 그대로다
  let `repeat`: ScheduleRepeat?
  /// 반복 일정의 가까운 회차(오늘부터 92일 안, 이른 순서). 반복이 없으면 nil
  let occurrences: [ScheduleOccurrence]?
  let replaces: Int?
  let replacesScheduleId: String?
  /// 보강으로 표시한 일정(반복이 아닌 일정에만, 서버 activity.md "쉬는 날과 회차 예외")
  let makeup: Bool
  /// 반복 일정에서 "이 일정만" 고치거나 취소한 회차(날짜 순). 없으면 빈 목록
  let exceptions: [ScheduleException]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    phase = try container.decode(SchedulePhase.self, forKey: .phase)
    title = try container.decode(String.self, forKey: .title)
    from = try container.decodeIfPresent(ActivityMoment.self, forKey: .from)
    to = try container.decodeIfPresent(ActivityMoment.self, forKey: .to)
    dateLabel = try container.decodeIfPresent(String.self, forKey: .dateLabel)
    statusOptions =
      try container.decodeIfPresent([ScheduleStatusOption].self, forKey: .statusOptions) ?? []
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    onlineUrl = try container.decodeIfPresent(String.self, forKey: .onlineUrl)
    online =
      try container.decodeIfPresent(Bool.self, forKey: .online) == true
      || ActivityLabels.nonEmpty(onlineUrl) != nil
    `repeat` = try container.decodeIfPresent(ScheduleRepeat.self, forKey: .repeat)
    occurrences = try container.decodeIfPresent([ScheduleOccurrence].self, forKey: .occurrences)
    replaces = try container.decodeIfPresent(Int.self, forKey: .replaces)
    replacesScheduleId = try container.decodeIfPresent(String.self, forKey: .replacesScheduleId)
    makeup = try container.decodeIfPresent(Bool.self, forKey: .makeup) ?? false
    exceptions =
      try container.decodeIfPresent([ScheduleException].self, forKey: .exceptions) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, phase, title, from, to, dateLabel, statusOptions, place, onlineUrl, online, `repeat`,
      occurrences, replaces, replacesScheduleId, makeup, exceptions
  }
}

/// 반복 일정의 회차 하나를 "이 일정만" 고치거나 취소한 것. `date`는 그 회차의 원래 시작 날짜이고, 바꾸지 않은 칸은 nil이라 일정의 값을 쓴다.
/// 취소한 회차와 쉬는 날의 회차는 `occurrences` · 시간표 · 오늘에서 빠져 오므로 화면은 이것으로 취소를 알린다
nonisolated struct ScheduleException: Decodable, Hashable, Sendable {
  let date: CalendarDay
  let cancelled: Bool
  let title: String?
  let fromTime: ClockTime?
  let toTime: ClockTime?
  let place: ActivityPlace?
  /// 바꾼 접속 링크(볼 수 있는 사람에게만)
  let onlineUrl: String?
  /// 접속 링크를 바꿨는지(링크를 볼 수 없어도 true, 서버 #313)
  let online: Bool

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    let text = try container.decode(String.self, forKey: .date)
    guard let date = CalendarDay(isoDate: text) else {
      throw DecodingError.dataCorruptedError(
        forKey: .date, in: container, debugDescription: "yyyy-MM-dd 날짜가 아닙니다: \(text)")
    }
    self.date = date
    cancelled = try container.decodeIfPresent(Bool.self, forKey: .cancelled) ?? false
    title = try container.decodeIfPresent(String.self, forKey: .title)
    fromTime = try container.decodeIfPresent(String.self, forKey: .fromTime).flatMap(
      ClockTime.init(text:))
    toTime = try container.decodeIfPresent(String.self, forKey: .toTime).flatMap(
      ClockTime.init(text:))
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    onlineUrl = try container.decodeIfPresent(String.self, forKey: .onlineUrl)
    online =
      try container.decodeIfPresent(Bool.self, forKey: .online) == true
      || ActivityLabels.nonEmpty(onlineUrl) != nil
  }

  private enum CodingKeys: String, CodingKey {
    case date, cancelled, title, fromTime, toTime, place, onlineUrl, online
  }
}

/// 반복 규칙(서버 activity.md "반복"). 시작 날짜(`from`)가 첫 회차이고 주는 일요일부터 센다.
/// 비운 칸(`weekdays` · `monthly` · `month`)은 시작 날짜를 따른다. `until` · `count`가 둘 다 없으면 끝이 없다
nonisolated struct ScheduleRepeat: Decodable, Hashable, Sendable {
  let frequency: RepeatFrequency
  /// 몇 일 · 주 · 개월 · 년마다(1~99)
  let interval: Int
  /// `WEEKLY`의 요일(일요일부터 차례로). 비어 있으면 시작 날짜의 요일
  let weekdays: [ScheduleWeekday]
  /// `MONTHLY` · `YEARLY`의 날
  let monthly: RepeatMonthly?
  /// `YEARLY`의 달(1~12)
  let month: Int?
  /// 이 날까지(그날 포함)
  let until: CalendarDay?
  /// 회차 수(건너뛸 날을 빼기 전에 센다)
  let count: Int?
  let skipDates: [CalendarDay]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    frequency = try container.decode(RepeatFrequency.self, forKey: .frequency)
    interval = try container.decodeIfPresent(Int.self, forKey: .interval) ?? 1
    weekdays = try container.decodeIfPresent([ScheduleWeekday].self, forKey: .weekdays) ?? []
    monthly = try container.decodeIfPresent(RepeatMonthly.self, forKey: .monthly)
    month = try container.decodeIfPresent(Int.self, forKey: .month)
    until = try container.decodeIfPresent(String.self, forKey: .until).map {
      try Self.day($0, container, .until)
    }
    count = try container.decodeIfPresent(Int.self, forKey: .count)
    skipDates = try (container.decodeIfPresent([String].self, forKey: .skipDates) ?? []).map {
      try Self.day($0, container, .skipDates)
    }
  }

  private static func day(
    _ text: String, _ container: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys
  ) throws -> CalendarDay {
    guard let day = CalendarDay(isoDate: text) else {
      throw DecodingError.dataCorruptedError(
        forKey: key, in: container, debugDescription: "yyyy-MM-dd 날짜가 아닙니다: \(text)")
    }
    return day
  }

  private enum CodingKeys: String, CodingKey {
    case frequency, interval, weekdays, monthly, month, until, count, skipDates
  }
}

/// 반복 빈도. 서버가 값을 늘리면 `unknown`
nonisolated enum RepeatFrequency: String, Hashable, Sendable {
  case daily = "DAILY"
  case weekly = "WEEKLY"
  case monthly = "MONTHLY"
  case yearly = "YEARLY"
  case unknown = "UNKNOWN"
}

extension RepeatFrequency: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = RepeatFrequency(rawValue: text) ?? .unknown
  }
}

nonisolated enum ScheduleWeekday: String, Decodable, Hashable, Sendable {
  case sunday = "SUNDAY"
  case monday = "MONDAY"
  case tuesday = "TUESDAY"
  case wednesday = "WEDNESDAY"
  case thursday = "THURSDAY"
  case friday = "FRIDAY"
  case saturday = "SATURDAY"
}

/// 매월 · 매년의 날: `day`(그달의 15일)나 `nth` · `weekday`(셋째 주 토요일, 마지막 주는 -1) 가운데 한쪽만 값이 있다
nonisolated struct RepeatMonthly: Decodable, Hashable, Sendable {
  let day: Int?
  let nth: Int?
  let weekday: ScheduleWeekday?
}

/// 펼친 회차 하나. `to`는 일정에 끝이 있을 때만 있다. "이 일정만" 고친 회차는 `changed`가 true이고 바꾼 시각이 `from` · `to`에,
/// 바꾼 제목 · 장소 · 접속 링크가 `title` · `place` · `onlineUrl`에 있다(바꾸지 않은 칸은 nil)
nonisolated struct ScheduleOccurrence: Decodable, Hashable, Sendable {
  let from: ActivityMoment
  let to: ActivityMoment?
  let changed: Bool
  let title: String?
  let place: ActivityPlace?
  /// 이 회차만 바꾼 접속 링크(볼 수 있는 사람에게만)
  let onlineUrl: String?
  /// 이 회차만 접속 링크를 바꿨는지(링크를 볼 수 없어도 true, 서버 #313)
  let online: Bool

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    from = try container.decode(ActivityMoment.self, forKey: .from)
    to = try container.decodeIfPresent(ActivityMoment.self, forKey: .to)
    changed = try container.decodeIfPresent(Bool.self, forKey: .changed) ?? false
    title = try container.decodeIfPresent(String.self, forKey: .title)
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    onlineUrl = try container.decodeIfPresent(String.self, forKey: .onlineUrl)
    online =
      try container.decodeIfPresent(Bool.self, forKey: .online) == true
      || ActivityLabels.nonEmpty(onlineUrl) != nil
  }

  private enum CodingKeys: String, CodingKey {
    case from, to, changed, title, place, onlineUrl, online
  }
}

/// 참여 방식(서버 activity.md "참여 방식"). 모르는 값은 바깥 신청 링크로 다룬다
nonisolated enum JoinMode: String, Hashable, Sendable {
  /// 바깥 신청 링크(`applyUrl`)로 지원한다
  case external = "EXTERNAL"
  /// 앱에서 바로 참여한다
  case instant = "INSTANT"
  /// 앱에서 신청하고 개설자가 승인 · 거절한다
  case approval = "APPROVAL"
}

extension JoinMode: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = JoinMode(rawValue: text) ?? .external
  }
}

// MARK: 구분(캠퍼스 · 트랙)

/// 구분 묶음. 목록(`ActivityTrackSummary`)과 상세(`ActivityTrack`)가 항목의 모양만 다르다.
/// `label`은 분류(`TRACK` · `FIELD` · `JOB_FAMILY` · `REGION` · `CUSTOM`)이고 화면 글은 `name`이다.
/// `icon`이 없거나 모르는 값이면 `FORK`로 그린다.
/// `hideOtherTracks`는 "다른 트랙의 일정 가리기"(서버 activity.md "트랙 설정", V71): 켜면 확정된 참가자에게는 공통과 자기 트랙의 것만 온다.
/// 활동 한 건에만 실리고 목록 요약 · 타임라인의 묶음에는 없어 false로 읽는다
nonisolated struct ActivityTrackGroup<Track: Decodable & Hashable & Sendable>: Decodable, Hashable,
  Identifiable, Sendable
{
  let id: String
  let label: String
  let name: String
  let icon: String?
  let tracks: [Track]
  let hideOtherTracks: Bool
  /// 트랙을 정하는 방식(서버 activity.md "구분의 방식"): `APPLY`(지원할 때 고름) · `PICK`(골라 담기) · `ASSIGN`(호스트가 배정).
  /// 빠지면 서버 기본값인 `APPLY`로 읽는다
  let mode: String

  /// 지원할 때 고르는 구분(앱 참여 신청 시트가 묻는다)
  var isChosenOnApply: Bool { mode == "APPLY" }

  init(
    id: String, label: String, name: String, icon: String?, tracks: [Track],
    hideOtherTracks: Bool = false, mode: String = "APPLY"
  ) {
    self.id = id
    self.label = label
    self.name = name
    self.icon = icon
    self.tracks = tracks
    self.hideOtherTracks = hideOtherTracks
    self.mode = mode
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    label = try container.decode(String.self, forKey: .label)
    name = try container.decode(String.self, forKey: .name)
    icon = try container.decodeIfPresent(String.self, forKey: .icon)
    tracks = try container.decode([Track].self, forKey: .tracks)
    hideOtherTracks = try container.decodeIfPresent(Bool.self, forKey: .hideOtherTracks) ?? false
    mode = try container.decodeIfPresent(String.self, forKey: .mode) ?? "APPLY"
  }

  private enum CodingKeys: String, CodingKey {
    case id, label, name, icon, tracks, hideOtherTracks, mode
  }
}

/// 목록 행의 구분 항목: 이름과 그 항목이 덮어쓴 장소(덮어쓰지 않으면 nil)만
nonisolated struct ActivityTrackSummary: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let place: ActivityPlace?
  /// 정원이 찼다(활동 한 건에서 옮겨 온 값. 목록 요약에는 없다)
  var full: Bool? = nil
}

/// 상세의 구분 항목: 기본값을 덮어쓰는 값(`overrides`)을 그대로 가진다. 고른 항목으로 정한 값은 `Activity.resolved`
nonisolated struct ActivityTrack: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let overrides: ActivityTrackOverrides
  /// 트랙별 정원("지원할 때 고름" 구분의 항목만, 서버 activity.md "트랙 설정"). 없으면 nil.
  /// 지금 확정된 수는 공개되지 않는다
  let capacity: Int?
  /// 정원을 둔 항목의 확정된 수가 정원에 닿았다(서버 #277, 활동 한 건에만. 그 밖은 nil). 그래도 신청은 409 `TRACK_FULL`로 지켜진다
  let full: Bool?
}

/// 덮어쓰기: nil이면 덮어쓰지 않는다(기본값을 따른다). 서버는 빈 값을 덮어쓰지 않는 것으로 저장해 nil이 아닌 값은 비어 있지 않다.
/// 일정은 비어 있으면 대신하거나 더하는 일정이 없다
nonisolated struct ActivityTrackOverrides: Decodable, Hashable, Sendable {
  let place: ActivityPlace?
  /// 필수 조건
  let eligibility: [String]?
  /// 우대 조건(필수 조건과 따로 덮어쓴다)
  let preferredEligibility: [String]?
  let fee: String?
  let benefits: [String]?
  let period: ActivityRange?
  let schedules: [ActivitySchedule]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    eligibility = try container.decodeIfPresent([String].self, forKey: .eligibility)
    preferredEligibility = try container.decodeIfPresent(
      [String].self, forKey: .preferredEligibility)
    fee = try container.decodeIfPresent(String.self, forKey: .fee)
    benefits = try container.decodeIfPresent([String].self, forKey: .benefits)
    period = try container.decodeIfPresent(ActivityRange.self, forKey: .period)
    schedules = try container.decodeIfPresent([ActivitySchedule].self, forKey: .schedules) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case place, eligibility, preferredEligibility, fee, benefits, period, schedules
  }
}

// MARK: 활동

/// 공개 목록의 활동 한 줄(`GET /v1/activities`의 `items`): 행에 보이는 만큼만 온다.
/// 일정 · 자격 · 참여비 · 혜택 · 링크는 없다(상세에서 받는다)
nonisolated struct ActivitySummary: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let programId: String
  let name: String
  let recruitment: ActivityRange
  let period: ActivityRange
  let place: ActivityPlace?
  let trackGroups: [ActivityTrackGroup<ActivityTrackSummary>]
  let recruitmentStatus: RecruitmentStatus
  let program: Program

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    programId = try container.decode(String.self, forKey: .programId)
    name = try container.decode(String.self, forKey: .name)
    recruitment =
      try container.decodeIfPresent(ActivityRange.self, forKey: .recruitment) ?? .empty
    period = try container.decodeIfPresent(ActivityRange.self, forKey: .period) ?? .empty
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    trackGroups =
      try container.decodeIfPresent(
        [ActivityTrackGroup<ActivityTrackSummary>].self, forKey: .trackGroups) ?? []
    recruitmentStatus = try container.decode(RecruitmentStatus.self, forKey: .recruitmentStatus)
    program = try container.decode(Program.self, forKey: .program)
  }

  private enum CodingKeys: String, CodingKey {
    case id, programId, name, recruitment, period, place, trackGroups, recruitmentStatus, program
  }
}

/// 활동 한 건(`GET /v1/activities/{id}`). 관리 화면용 `trackConflicts`는 읽지 않는다
nonisolated struct Activity: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let programId: String
  let name: String
  let recruitment: ActivityRange
  let period: ActivityRange
  let place: ActivityPlace?
  /// 신청 링크(`https`)
  let applyUrl: String?
  /// 공식 안내(`https`)
  let officialUrl: String?
  /// 자격의 필수 조건
  let eligibility: [String]
  /// 자격의 우대 조건
  let preferredEligibility: [String]
  let fee: String?
  let benefits: [String]
  let schedules: [ActivitySchedule]
  let trackGroups: [ActivityTrackGroup<ActivityTrack>]
  let recruitmentStatus: RecruitmentStatus
  let program: Program
  let joinMode: JoinMode
  /// 정원(앱 참여에만). 없으면 제한 없음
  let capacity: Int?
  /// 최소 인원(앱 참여에만)
  let minParticipants: Int?
  /// 개설자가 모집을 닫은 시각. 닫았으면 모집 상태는 `CLOSED`다
  let closedAt: Date?
  /// 이 활동이 고른 관련 활동(활동 하나 또는 시리즈). 없거나 보는 사람에게 열리지 않으면 nil.
  /// 모양이 달라도 활동 전체는 읽는다(곁가지라)
  let related: RelatedActivity?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    programId = try container.decode(String.self, forKey: .programId)
    name = try container.decode(String.self, forKey: .name)
    recruitment =
      try container.decodeIfPresent(ActivityRange.self, forKey: .recruitment) ?? .empty
    period = try container.decodeIfPresent(ActivityRange.self, forKey: .period) ?? .empty
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    applyUrl = try container.decodeIfPresent(String.self, forKey: .applyUrl)
    officialUrl = try container.decodeIfPresent(String.self, forKey: .officialUrl)
    eligibility = try container.decodeIfPresent([String].self, forKey: .eligibility) ?? []
    preferredEligibility =
      try container.decodeIfPresent([String].self, forKey: .preferredEligibility) ?? []
    fee = try container.decodeIfPresent(String.self, forKey: .fee)
    benefits = try container.decodeIfPresent([String].self, forKey: .benefits) ?? []
    schedules = try container.decodeIfPresent([ActivitySchedule].self, forKey: .schedules) ?? []
    trackGroups =
      try container.decodeIfPresent(
        [ActivityTrackGroup<ActivityTrack>].self, forKey: .trackGroups) ?? []
    recruitmentStatus = try container.decode(RecruitmentStatus.self, forKey: .recruitmentStatus)
    program = try container.decode(Program.self, forKey: .program)
    joinMode = try container.decodeIfPresent(JoinMode.self, forKey: .joinMode) ?? .external
    capacity = try container.decodeIfPresent(Int.self, forKey: .capacity)
    minParticipants = try container.decodeIfPresent(Int.self, forKey: .minParticipants)
    closedAt = try container.decodeIfPresent(Date.self, forKey: .closedAt)
    related = (try? container.decodeIfPresent(RelatedActivity.self, forKey: .related)) ?? nil
  }

  private enum CodingKeys: String, CodingKey {
    case id, programId, name, recruitment, period, place, applyUrl, officialUrl, eligibility,
      preferredEligibility, fee, benefits, schedules, trackGroups, recruitmentStatus, program,
      joinMode, capacity, minParticipants, closedAt, related
  }
}

extension ActivityRange {
  /// 시작과 끝을 모두 모른다
  nonisolated static let empty = ActivityRange(from: nil, to: nil)

  nonisolated init(from: ActivityMoment?, to: ActivityMoment?) {
    self.from = from
    self.to = to
  }
}

/// `GET /v1/activities`의 한 쪽. `totalCount`는 쪽과 관계없는 조건에 맞는 활동 수다
nonisolated struct ActivityPage: Decodable, Sendable {
  let items: [ActivitySummary]
  let totalCount: Int
}
