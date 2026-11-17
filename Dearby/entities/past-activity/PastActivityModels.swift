import Foundation

// 지난 활동 추가의 등록 요청(서버 participation.md "등록 요청과 개인 기록"): 목록에 없는 활동을 적으면 곧바로 개인 기록이 되고,
// 운영자가 활동으로 만들거나 이어 주면 그 활동의 참가 기록으로 바뀐다(반려하면 개인 기록으로 남는다)

/// 내 등록 요청 한 건(`GET /v1/past-activity-requests/me`의 항목). 이어진 것 · 반려된 것까지 온다
nonisolated struct PastActivityRequest: Decodable, Hashable, Identifiable, Sendable {
  /// 적은 값. `requestStatus`는 요청의 `status`다
  let record: PersonalRecordValue
  /// 이어진 활동(`LINKED`이고 활동이 남아 있을 때)
  let activity: MetActivity?
  let createdAt: Date?

  var id: String { record.id }
  var status: PastRequestStatus { record.requestStatus ?? .unknown }

  init(record: PersonalRecordValue, activity: MetActivity?, createdAt: Date?) {
    self.record = record
    self.activity = activity
    self.createdAt = createdAt
  }

  init(from decoder: any Decoder) throws {
    record = try PersonalRecordValue(from: decoder)
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activity = try? container.decodeIfPresent(MetActivity.self, forKey: .activity)
    createdAt = try? container.decodeIfPresent(Date.self, forKey: .createdAt)
  }

  private enum CodingKeys: String, CodingKey {
    case activity, createdAt
  }
}

/// `GET /v1/past-activity-requests/me`의 응답
nonisolated struct PastActivityRequestList: Decodable, Sendable {
  let items: [PastActivityRequest]
}

/// `POST /v1/past-activity-requests` · `PUT …/{id}`의 본문. 빈 칸(끝 달 · 링크)은 보내지 않는다(끝 달이 없으면 아직 하는 중)
nonisolated struct PastActivityBody: Encodable, Sendable {
  let name: String
  /// 이미 있는 조직을 골랐을 때
  let organizationId: String?
  /// 목록에 없어 직접 적은 조직
  let organizationName: String?
  let kind: String
  let from: String
  let to: String?
  let url: String?
  let completed: Bool
}

/// 지난 활동 추가 폼의 입력. 서버 규칙: 이름 · 조직 이름 한 줄 100자, 시작은 1970-01부터 이번 달까지, 끝은 시작 이후 2년 뒤까지,
/// 링크는 https 500자, 이벤트 종류에는 수료가 없다
nonisolated struct PastActivityDraft: Equatable, Sendable {
  var name: String
  var organization: CurrentJobDraft.Organization?
  /// 고르기 전에는 nil
  var kind: String?
  var from: YearMonth
  /// nil이면 아직 하는 중
  var to: YearMonth?
  var url: String
  var completed: Bool

  /// 새 기록: 시작과 끝은 이번 달
  init(now: Date = .now) {
    name = ""
    organization = nil
    kind = nil
    from = .current(now: now)
    to = .current(now: now)
    url = ""
    completed = false
  }

  /// 고치기: 저장된 값에서 시작한다
  init(_ value: PersonalRecordValue) {
    name = value.name
    organization =
      value.organization.map { .listed(id: $0.id, name: $0.name) }
      ?? ActivityLabels.nonEmpty(value.organizationName).map { .named($0) }
    kind = value.kind
    from = value.from ?? .current()
    to = value.to
    url = value.url ?? ""
    completed = value.completed
  }

  static let maxLine = 100
  static let maxURL = 500
  /// 끝은 시작 이후 이만큼(달)까지
  static let maxMonths = 24

  var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  var trimmedURL: String { url.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// 끝이 시작보다 앞서 있다(같은 달은 된다)
  var isBackwards: Bool {
    if let to { to < from } else { false }
  }

  /// 끝이 시작 이후 2년을 넘는다
  func isTooLong(now: Date = .now) -> Bool {
    guard let to else { return false }
    return Self.months(from: from, to: to) > Self.maxMonths
  }

  /// 시작이 이번 달보다 뒤다(지난 활동만 적는다)
  func startsInFuture(now: Date = .now) -> Bool { from > .current(now: now) }

  /// 링크는 https만 받는다(비어 있으면 없는 것)
  var isURLValid: Bool {
    guard !trimmedURL.isEmpty else { return true }
    guard trimmedURL.lowercased().hasPrefix("https://"), trimmedURL.count > "https://".count,
      trimmedURL.count <= Self.maxURL
    else { return false }
    return URL(string: trimmedURL) != nil
  }

  /// 이벤트 종류에는 수료가 없다(서버가 400 `completed`로 막는다)
  var allowsCompletion: Bool { kind != nil && !Self.eventKinds.contains(kind ?? "") }

  /// `ProgramMode.EVENT`인 종류(서버 program.md "종류")
  static let eventKinds: Set<String> = ["CONFERENCE", "MEETUP", "LECTURE", "WORKSHOP"]

  func isValid(now: Date = .now) -> Bool {
    !trimmedName.isEmpty && organization != nil && kind != nil && !isBackwards && !isTooLong()
      && !startsInFuture(now: now) && isURLValid
  }

  var body: PastActivityBody? {
    guard let organization, let kind else { return nil }
    return PastActivityBody(
      name: trimmedName, organizationId: organization.listedID,
      organizationName: organization.listedID == nil ? organization.name : nil, kind: kind,
      from: from.apiValue, to: to?.apiValue, url: trimmedURL.isEmpty ? nil : trimmedURL,
      completed: allowsCompletion && completed)
  }

  private static func months(from: YearMonth, to: YearMonth) -> Int {
    (to.year - from.year) * 12 + (to.month - from.month)
  }
}

/// 지난 활동 추가의 실패 문구
nonisolated enum PastActivityFailure {
  static let fallback = "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"

  /// "참여했어요" · 거두기 · 요청 취소의 실패(서버 participation.md "참여했어요"의 오류)
  static func attendanceMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: return "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError:
      switch (error.status, error.code) {
      case (409, "USE_APPLICATION"?): return "지금 모집 중인 활동이에요. 활동 상세에서 신청해 주세요"
      case (409, "APPLICATION_EXISTS"?): return "이미 신청한 활동이에요. 신청 내용은 활동 상세에서 볼 수 있어요"
      case (409, "APPLICATION_REJECTED"?): return "이 활동은 신청이 거절돼 참여를 남길 수 없어요"
      case (409, "NOT_PROGRAM"?): return "이벤트에는 수료가 없어요"
      case (409, "APP_JOIN_ACTIVITY"?): return "주최 측이 연 활동은 요청을 취소해 주세요"
      case (404, _): return "활동을 찾을 수 없어요"
      case (429, _): return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
      default: return "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요"
      }
    default: return fallback
    }
  }

  /// 등록 요청 저장 · 고치기 · 지우기의 실패
  static func requestMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: return "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError:
      switch (error.status, error.code) {
      case (409, "PAST_ACTIVITY_LINKED"?): return "이미 활동에 이어진 기록이라 고칠 수 없어요"
      case (404, "PAST_ACTIVITY_NOT_FOUND"?): return "이미 지워진 기록이에요"
      case (404, _): return "고른 조직을 찾을 수 없어요. 다시 골라 주세요"
      case (400, _): return error.detail ?? "입력한 내용을 확인해 주세요"
      case (429, _): return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
      default: return fallback
      }
    default: return fallback
    }
  }

  /// 고치려던 요청이 이미 없거나 이어졌다: 목록을 다시 받아 맞추고 시트를 닫는다
  static func isRecordGone(_ error: Error) -> Bool {
    guard case let error as APIError = error else { return false }
    return error.code == "PAST_ACTIVITY_LINKED" || error.code == "PAST_ACTIVITY_NOT_FOUND"
  }
}
