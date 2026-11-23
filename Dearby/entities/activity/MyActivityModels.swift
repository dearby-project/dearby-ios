import Foundation

// 내 활동 응답 모델(서버 participation.md "내 활동(응답 하나)"). 날짜는 활동 모델과 같이 `CalendarDay` · `ClockTime`으로 읽고,
// 시각(`savedAt` · `recordedAt`)은 APIClient의 ISO 8601 해석을 따른다. 열거 값은 서버가 늘려도 목록 전체가 깨지지 않게 받는다

/// 담은 방식. 내 활동 목록은 지원함 · 찜만 준다(캘린더에만은 한 건 조회에만 나온다)
nonisolated enum MySaveType: String, Hashable, Sendable {
  case applied = "APPLIED"
  case bookmarked = "BOOKMARKED"
  case calendarOnly = "CALENDAR_ONLY"
  /// 서버가 값을 늘렸을 때
  case unknown = "UNKNOWN"
}

extension MySaveType: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = MySaveType(rawValue: text) ?? .unknown
  }
}

/// 화면 상태(서버 "화면 상태"). 캘린더에만 담은 활동은 서버가 null로 준다
nonisolated enum MyActivityStatus: String, Hashable, Sendable {
  case participating = "PARTICIPATING"
  case waiting = "WAITING"
  case selecting = "SELECTING"
  /// 호스트가 연 활동에 "참여했어요"로 낸 참여 확인 요청이 호스트의 확인을 기다리는 중(서버 participation.md "화면 상태"). 선발 과정에 서지 않는다
  case awaitingConfirmation = "AWAITING_CONFIRMATION"
  case bookmarked = "BOOKMARKED"
  case ended = "ENDED"
  case unknown = "UNKNOWN"
}

extension MyActivityStatus: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = MyActivityStatus(rawValue: text) ?? .unknown
  }
}

/// 선발 진행. 지원함으로 담은 활동에만 있다
nonisolated enum MySelectionStatus: String, Hashable, Sendable {
  case failed = "FAILED"
  case remaining = "REMAINING"
  case done = "DONE"
  case unknown = "UNKNOWN"
}

extension MySelectionStatus: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = MySelectionStatus(rawValue: text) ?? .unknown
  }
}

/// 끝난 까닭(`ENDED`일 때만). 둘 다면 `FAILED`다
nonisolated enum MyEndReason: String, Hashable, Sendable {
  case failed = "FAILED"
  case periodOver = "PERIOD_OVER"
  case unknown = "UNKNOWN"
}

extension MyEndReason: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = MyEndReason(rawValue: text) ?? .unknown
  }
}

/// 앱 안에서 참여를 받는 활동의 승인 상태. 없으면 본인 기록이다
nonisolated enum MyApprovalStatus: String, Hashable, Sendable {
  case pending = "PENDING"
  case approved = "APPROVED"
  case rejected = "REJECTED"
  case unknown = "UNKNOWN"
}

extension MyApprovalStatus: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = MyApprovalStatus(rawValue: text) ?? .unknown
  }
}

/// 다음 일정의 종류
nonisolated enum MyNextType: String, Hashable, Sendable {
  case recruitmentStart = "RECRUITMENT_START"
  case recruitmentEnd = "RECRUITMENT_END"
  case schedule = "SCHEDULE"
  case periodStart = "PERIOD_START"
  case periodEnd = "PERIOD_END"
  case unknown = "UNKNOWN"
}

extension MyNextType: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = MyNextType(rawValue: text) ?? .unknown
  }
}

/// 지나지 않은 것 가운데 가장 이른 일정. `at`의 시각을 모르면 `time`이 nil이다
nonisolated struct MyNextMoment: Decodable, Hashable, Sendable {
  let type: MyNextType
  /// `SCHEDULE`일 때만
  let scheduleId: String?
  let at: ActivityMoment
}

/// 그 일정에 내가 남긴 결과. `kind` · `label`은 그 선택지의 지금 값이다
nonisolated struct MyStageRecord: Decodable, Hashable, Sendable {
  let statusOptionId: String
  /// `PASSED` · `FAILED` · `OTHER`
  let kind: String
  let label: String
  let recordedAt: Date
}

/// 고른 구분으로 해석한 일정 한 줄. 활동 일정(`ActivitySchedule`)에 내 기록(`record`)이 붙는다.
/// 기록은 지원함으로 담았을 때만 실린다
nonisolated struct MyActivitySchedule: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let phase: SchedulePhase
  let title: String
  let from: ActivityMoment?
  let to: ActivityMoment?
  let dateLabel: String?
  let statusOptions: [ScheduleStatusOption]
  let record: MyStageRecord?
  /// 반복 일정인지(서버 `repeat`가 있다). 쉬는 날은 반복 일정의 회차만 뺀다
  let isRepeating: Bool

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    isRepeating =
      container.contains(.repeating) && (try? container.decodeNil(forKey: .repeating)) == false
    id = try container.decode(String.self, forKey: .id)
    phase = try container.decode(SchedulePhase.self, forKey: .phase)
    title = try container.decode(String.self, forKey: .title)
    from = try container.decodeIfPresent(ActivityMoment.self, forKey: .from)
    to = try container.decodeIfPresent(ActivityMoment.self, forKey: .to)
    dateLabel = try container.decodeIfPresent(String.self, forKey: .dateLabel)
    statusOptions =
      try container.decodeIfPresent([ScheduleStatusOption].self, forKey: .statusOptions) ?? []
    record = try container.decodeIfPresent(MyStageRecord.self, forKey: .record)
  }

  private enum CodingKeys: String, CodingKey {
    case id, phase, title, from, to, dateLabel, statusOptions, record
    case repeating = "repeat"
  }
}

/// 고른 구분으로 해석한 값(서버 "구분 해석과 기록"). 고르지 않았으면 활동의 기본값 그대로다
nonisolated struct MyResolvedActivity: Decodable, Hashable, Sendable {
  let place: ActivityPlace?
  /// 필수 자격
  let eligibility: [String]
  /// 우대 자격
  let preferredEligibility: [String]
  let fee: String?
  let benefits: [String]
  let period: ActivityRange
  let schedules: [MyActivitySchedule]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    eligibility = try container.decodeIfPresent([String].self, forKey: .eligibility) ?? []
    preferredEligibility =
      try container.decodeIfPresent([String].self, forKey: .preferredEligibility) ?? []
    fee = try container.decodeIfPresent(String.self, forKey: .fee)
    benefits = try container.decodeIfPresent([String].self, forKey: .benefits) ?? []
    period = try container.decodeIfPresent(ActivityRange.self, forKey: .period) ?? .empty
    schedules = try container.decodeIfPresent([MyActivitySchedule].self, forKey: .schedules) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case place, eligibility, preferredEligibility, fee, benefits, period, schedules
  }
}

/// 내 활동 하나(`GET /v1/my-activities`의 `items`, 한 건 조회, 담기 · 단계 기록의 응답).
/// 상태 · 다음 일정 · 날짜는 저장한 값이 아니라 응답을 만든 시각의 값이다. 캘린더에만 담은 활동은 `status`가 nil이다
nonisolated struct MyActivity: Decodable, Hashable, Identifiable, Sendable {
  let activityId: String
  let saveType: MySaveType
  /// 고른 구분 항목(묶음 순서)
  let trackIds: [String]
  let savedAt: Date
  let status: MyActivityStatus?
  let selectionStatus: MySelectionStatus?
  let endReason: MyEndReason?
  /// 선발 중일 때 남은 단계 가운데 첫 단계의 일정 id. 단계 이름 없이 "선발 중"만 보일 때는 nil
  let currentStageId: String?
  let next: MyNextMoment?
  /// 참여 이력의 날짜(서울 달력). 늘 값이 있다
  let date: CalendarDay
  let resolved: MyResolvedActivity
  let approvalStatus: MyApprovalStatus?
  let activity: ActivitySummary

  /// 수료(서버 participation.md "수료"). 참가자가 아니거나 수료가 아니면 nil
  let completion: MyCompletion?
  /// 팀으로 지원한 신청이면 그 팀(서버 team.md "팀으로 지원하기"). 개인 신청 · 활동 안에서 든 팀은 nil
  let teamId: String?

  /// 본인이 남긴 기록인가("본인이 기록함"): 앱 참여 신청이 아닌 기록(서버 participation.md "지난 활동 추가")
  let selfRecorded: Bool
  /// 수집한 활동에 "참여했어요"를 누른 때(본인 기록의 참가 확정). 누르지 않았으면 nil
  let attendedAt: Date?
  /// 호스트가 연 활동에 "참여했어요"로 낸 참여 확인 요청이다. 상태는 `approvalStatus`(`PENDING`이면 "확인 기다리는 중")
  let confirmationRequest: Bool
  /// 참여 확인 요청에서 수료했다고 했는지
  let requestedCompletion: Bool

  var id: String { activityId }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activityId = try container.decode(String.self, forKey: .activityId)
    saveType = try container.decode(MySaveType.self, forKey: .saveType)
    trackIds = try container.decodeIfPresent([String].self, forKey: .trackIds) ?? []
    savedAt = try container.decode(Date.self, forKey: .savedAt)
    status = try container.decodeIfPresent(MyActivityStatus.self, forKey: .status)
    selectionStatus = try container.decodeIfPresent(
      MySelectionStatus.self, forKey: .selectionStatus)
    endReason = try container.decodeIfPresent(MyEndReason.self, forKey: .endReason)
    currentStageId = try container.decodeIfPresent(String.self, forKey: .currentStageId)
    next = try container.decodeIfPresent(MyNextMoment.self, forKey: .next)
    let dateText = try container.decode(String.self, forKey: .date)
    guard let date = CalendarDay(isoDate: dateText) else {
      throw DecodingError.dataCorruptedError(
        forKey: .date, in: container, debugDescription: "yyyy-MM-dd 날짜가 아닙니다: \(dateText)")
    }
    self.date = date
    resolved = try container.decode(MyResolvedActivity.self, forKey: .resolved)
    approvalStatus = try container.decodeIfPresent(MyApprovalStatus.self, forKey: .approvalStatus)
    activity = try container.decode(ActivitySummary.self, forKey: .activity)
    completion = try container.decodeIfPresent(MyCompletion.self, forKey: .completion)
    teamId = try container.decodeIfPresent(String.self, forKey: .teamId)
    selfRecorded = try container.decodeIfPresent(Bool.self, forKey: .selfRecorded) ?? false
    attendedAt = try container.decodeIfPresent(Date.self, forKey: .attendedAt)
    confirmationRequest =
      try container.decodeIfPresent(Bool.self, forKey: .confirmationRequest) ?? false
    requestedCompletion =
      try container.decodeIfPresent(Bool.self, forKey: .requestedCompletion) ?? false
  }

  private enum CodingKeys: String, CodingKey {
    case activityId, saveType, trackIds, savedAt, status, selectionStatus, endReason
    case currentStageId, next, date, resolved, approvalStatus, activity, completion, teamId
    case selfRecorded, attendedAt, confirmationRequest, requestedCompletion
  }

  /// 호스트의 확인을 기다리는 참여 확인 요청("확인 기다리는 중")
  var isAwaitingConfirmation: Bool { status == .awaitingConfirmation }
}

/// 수료 표시: 호스트가 표시했거나(`HOST`) 수집한 활동에서 본인이 남겼다(`SELF`, 화면은 "본인이 기록함")
nonisolated struct MyCompletion: Decodable, Hashable, Sendable {
  let completedAt: Date
  let recordedBy: String

  var isSelfRecorded: Bool { recordedBy == "SELF" }
}

/// `GET /v1/my-activities`의 한 쪽. 개인 기록(`kind: PERSONAL`)이 활동 줄 사이에 섞여 온다
nonisolated struct MyActivityPage: Decodable, Sendable {
  /// 서버 순서 그대로의 활동 줄과 개인 기록
  let entries: [MyActivityEntry]
  let totalCount: Int

  /// 활동 줄만(개인 기록은 뺀다)
  var items: [MyActivity] { entries.compactMap(\.activity) }

  private enum CodingKeys: String, CodingKey {
    case entries = "items"
    case totalCount
  }
}
