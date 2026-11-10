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
/// `replaces` · `replacesScheduleId`는 구분 항목의 일정(기본 일정을 대신하는 일정)에만 있다
nonisolated struct ActivitySchedule: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let phase: SchedulePhase
  let title: String
  let from: ActivityMoment?
  let to: ActivityMoment?
  let dateLabel: String?
  let statusOptions: [ScheduleStatusOption]
  let replaces: Int?
  let replacesScheduleId: String?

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
    replaces = try container.decodeIfPresent(Int.self, forKey: .replaces)
    replacesScheduleId = try container.decodeIfPresent(String.self, forKey: .replacesScheduleId)
  }

  private enum CodingKeys: String, CodingKey {
    case id, phase, title, from, to, dateLabel, statusOptions, replaces, replacesScheduleId
  }
}

// MARK: 구분(캠퍼스 · 트랙)

/// 구분 묶음. 목록(`ActivityTrackSummary`)과 상세(`ActivityTrack`)가 항목의 모양만 다르다.
/// `label`은 분류(`TRACK` · `FIELD` · `JOB_FAMILY` · `REGION` · `CUSTOM`)이고 화면 글은 `name`이다.
/// `icon`이 없거나 모르는 값이면 `FORK`로 그린다
nonisolated struct ActivityTrackGroup<Track: Decodable & Hashable & Sendable>: Decodable, Hashable,
  Identifiable, Sendable
{
  let id: String
  let label: String
  let name: String
  let icon: String?
  let tracks: [Track]
}

/// 목록 행의 구분 항목: 이름과 그 항목이 덮어쓴 장소(덮어쓰지 않으면 nil)만
nonisolated struct ActivityTrackSummary: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let place: ActivityPlace?
}

/// 상세의 구분 항목: 기본값을 덮어쓰는 값(`overrides`)을 그대로 가진다. 고르기와 해석은 활동 상세 이슈가 한다
nonisolated struct ActivityTrack: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let overrides: ActivityTrackOverrides
}

/// 덮어쓰기: nil이면 덮어쓰지 않는다(기본값을 따른다). 일정은 비어 있으면 대신하거나 더하는 일정이 없다
nonisolated struct ActivityTrackOverrides: Decodable, Hashable, Sendable {
  let place: ActivityPlace?
  let eligibility: [String]?
  let fee: String?
  let benefits: [String]?
  let period: ActivityRange?
  let schedules: [ActivitySchedule]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    eligibility = try container.decodeIfPresent([String].self, forKey: .eligibility)
    fee = try container.decodeIfPresent(String.self, forKey: .fee)
    benefits = try container.decodeIfPresent([String].self, forKey: .benefits)
    period = try container.decodeIfPresent(ActivityRange.self, forKey: .period)
    schedules = try container.decodeIfPresent([ActivitySchedule].self, forKey: .schedules) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case place, eligibility, fee, benefits, period, schedules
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
  let eligibility: [String]
  let fee: String?
  let benefits: [String]
  let schedules: [ActivitySchedule]
  let trackGroups: [ActivityTrackGroup<ActivityTrack>]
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
    applyUrl = try container.decodeIfPresent(String.self, forKey: .applyUrl)
    officialUrl = try container.decodeIfPresent(String.self, forKey: .officialUrl)
    eligibility = try container.decodeIfPresent([String].self, forKey: .eligibility) ?? []
    fee = try container.decodeIfPresent(String.self, forKey: .fee)
    benefits = try container.decodeIfPresent([String].self, forKey: .benefits) ?? []
    schedules = try container.decodeIfPresent([ActivitySchedule].self, forKey: .schedules) ?? []
    trackGroups =
      try container.decodeIfPresent(
        [ActivityTrackGroup<ActivityTrack>].self, forKey: .trackGroups) ?? []
    recruitmentStatus = try container.decode(RecruitmentStatus.self, forKey: .recruitmentStatus)
    program = try container.decode(Program.self, forKey: .program)
  }

  private enum CodingKeys: String, CodingKey {
    case id, programId, name, recruitment, period, place, applyUrl, officialUrl, eligibility, fee,
      benefits, schedules, trackGroups, recruitmentStatus, program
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
