import Foundation

// 활동의 타임라인(서버 participation.md "선발 단계 묶기" · "선발 과정 selection" · "활동의 타임라인").
// 활동 상세의 선발 과정 카드와 일정 카드의 재료다(`GET /v1/activities/{id}/timeline?trackIds=`)

/// 단계 안의 일정 하나(진행 일시 · 발표). 날짜를 가렸으면(`datesHidden`) `from` · `to` · `dateLabel`이 모두 nil이다
nonisolated struct StageStep: Decodable, Hashable, Sendable {
  let scheduleId: String
  let title: String
  let from: ActivityMoment?
  let to: ActivityMoment?
  let dateLabel: String?
}

/// 내 진행 상태: 지나간 단계 · 지금 단계 · 남은 단계 · 탈락을 남긴 단계. 모르는 값은 `unknown`
nonisolated enum StageStatus: String, Hashable, Sendable {
  case passed = "PASSED"
  case current = "CURRENT"
  case upcoming = "UPCOMING"
  case failed = "FAILED"
  case unknown = "UNKNOWN"
}

extension StageStatus: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = StageStatus(rawValue: text) ?? .unknown
  }
}

/// 선발 단계 하나: 진행 일정들(`steps`)과 발표(`announcement`)
nonisolated struct SelectionStage: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let steps: [StageStep]
  let announcement: StageStep?
  /// 지원함으로 담은 내 구분일 때만 있다. 방문자와 다른 구분을 둘러볼 때는 nil
  let status: StageStatus?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    steps = try container.decodeIfPresent([StageStep].self, forKey: .steps) ?? []
    announcement = try container.decodeIfPresent(StageStep.self, forKey: .announcement)
    status = try container.decodeIfPresent(StageStatus.self, forKey: .status)
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, steps, announcement, status
  }
}

/// 지금 단계에서 다음에 올 날짜
nonisolated struct SelectionNext: Decodable, Hashable, Sendable {
  /// `STEP`(진행 일정) · `ANNOUNCEMENT`(발표)
  let kind: String
  let scheduleId: String
  let at: ActivityMoment

  var isAnnouncement: Bool { kind == "ANNOUNCEMENT" }
}

nonisolated struct TimelineSelection: Decodable, Hashable, Sendable {
  let stages: [SelectionStage]
  let currentStageId: String?
  /// 지금 단계의 진행 일정이 모두 지나 발표만 남았는지
  let awaitingResult: Bool
  let next: SelectionNext?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    stages = try container.decodeIfPresent([SelectionStage].self, forKey: .stages) ?? []
    currentStageId = try container.decodeIfPresent(String.self, forKey: .currentStageId)
    awaitingResult = try container.decodeIfPresent(Bool.self, forKey: .awaitingResult) ?? false
    next = try container.decodeIfPresent(SelectionNext.self, forKey: .next)
  }

  private enum CodingKeys: String, CodingKey {
    case stages, currentStageId, awaitingResult, next
  }
}

/// 일정이 갈려 골라야 하는 구분의 항목
nonisolated struct TrackChoiceTrack: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
}

nonisolated struct TrackChoice: Decodable, Hashable, Sendable {
  /// 이 활동의 일정이 구분에 따라 갈리는지
  let required: Bool
  let groups: [ActivityTrackGroup<TrackChoiceTrack>]
  /// 이번 응답을 계산한 항목(묶음 순서)
  let trackIds: [String]
  /// 내 참가 기록이 고른 구분. 담지 않았거나 토큰이 없으면 nil
  let myTrackIds: [String]?
  /// 이번 응답이 내 구분으로 계산한 것인지
  let mine: Bool
}

/// `GET /v1/activities/{id}/timeline`
nonisolated struct ActivityTimeline: Decodable, Hashable, Sendable {
  let activityId: String
  let trackChoice: TrackChoice
  /// 갈리는 구분을 다 고르지 않아 날짜를 주지 않았다(단계 이름만 온다)
  let datesHidden: Bool
  let selection: TimelineSelection
  /// 고른 구분으로 해석한 활동 기간(개강 · 수료). 날짜를 가렸으면 nil
  let period: ActivityRange?
  /// 고른 구분으로 해석한 활동 일정(phase ACTIVITY)
  let schedules: [ActivitySchedule]
}
