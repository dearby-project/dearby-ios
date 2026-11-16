import Foundation

// 챕터와 과제(서버 assignment.md, 계약 02 "챕터와 과제")

/// 챕터 하나. 기간은 저장하지 않고 속한 일정과 과제로 서버가 계산한다(없으면 두 칸이 nil)
nonisolated struct ActivityChapter: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let scheduleIds: [String]
  let assignmentIds: [String]
  let period: ActivityRange

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    scheduleIds = try container.decodeIfPresent([String].self, forKey: .scheduleIds) ?? []
    assignmentIds = try container.decodeIfPresent([String].self, forKey: .assignmentIds) ?? []
    period =
      try container.decodeIfPresent(ActivityRange.self, forKey: .period)
      ?? ActivityRange(from: nil, to: nil)
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, scheduleIds, assignmentIds, period
  }
}

nonisolated struct ActivityChapterList: Decodable, Sendable {
  let chapters: [ActivityChapter]
}

/// 내가 낸 것
nonisolated struct AssignmentSubmission: Decodable, Hashable, Sendable {
  let links: [String]
  let memo: String?
  let submittedAt: Date
  let late: Bool
}

/// 과제 하나(참가자로 본 모양: `status` · `submission`)
nonisolated struct ActivityAssignment: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let activityId: String
  let chapterId: String?
  let title: String
  let description: String?
  let howToSubmit: String?
  let opensAt: ActivityMoment?
  let dueAt: ActivityMoment
  let acceptLate: Bool
  /// `NOT_SUBMITTED` · `SUBMITTED` · `LATE` · `MISSED`
  let status: String?
  let submission: AssignmentSubmission?

  /// 마감 순간(시각을 모르면 그날 23:59)
  var dueDate: Date { dueAt.day.date(at: dueAt.time ?? .endOfDay) }
  /// 낼 수 있기 시작하는 순간(시각을 모르면 그날 00:00). 없으면 바로
  var opensDate: Date? { opensAt.map { $0.day.date(at: $0.time ?? .startOfDay) } }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    activityId = try container.decode(String.self, forKey: .activityId)
    chapterId = try container.decodeIfPresent(String.self, forKey: .chapterId)
    title = try container.decode(String.self, forKey: .title)
    description = try container.decodeIfPresent(String.self, forKey: .description)
    howToSubmit = try container.decodeIfPresent(String.self, forKey: .howToSubmit)
    opensAt = try container.decodeIfPresent(ActivityMoment.self, forKey: .opensAt)
    dueAt = try container.decode(ActivityMoment.self, forKey: .dueAt)
    acceptLate = try container.decodeIfPresent(Bool.self, forKey: .acceptLate) ?? false
    status = try container.decodeIfPresent(String.self, forKey: .status)
    submission = try container.decodeIfPresent(AssignmentSubmission.self, forKey: .submission)
  }

  private enum CodingKeys: String, CodingKey {
    case id, activityId, chapterId, title, description, howToSubmit, opensAt, dueAt, acceptLate,
      status, submission
  }
}

/// `GET /v1/activities/{id}/assignments`
nonisolated struct ActivityAssignmentList: Decodable, Sendable {
  let host: Bool
  let items: [ActivityAssignment]
}

/// `PUT /v1/assignment-submissions/{assignmentId}` 본문
nonisolated struct AssignmentSubmissionBody: Encodable, Sendable {
  let links: [String]
  let memo: String?
}

extension ActivityMoment {
  /// 화면에서 만드는 순간(낸 시각 등)
  nonisolated init(day: CalendarDay, time: ClockTime?) {
    self.day = day
    self.time = time
  }
}
