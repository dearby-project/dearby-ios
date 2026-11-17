import Foundation

// 개인 기록(서버 participation.md "지난 활동 추가"의 "등록 요청과 개인 기록"): 목록에 없는 지난 활동을 사용자가 직접 적은 기록.
// 내 활동 · 프로필 활동 기록 · 명함 활동 기록의 줄이 `kind: PERSONAL`이면 `activityId` · `activity`가 null이고 `personal`에 값이 있다.
// 이 줄들은 활동 줄로 읽으면 디코딩이 깨지므로 `MyActivityEntry`가 먼저 갈라 읽는다

/// 요청의 상태. `PENDING`(운영자가 보기 전) · `LINKED`(활동에 이어짐) · `REJECTED`(반려). 개인 기록은 `PENDING` · `REJECTED`다
nonisolated enum PastRequestStatus: String, Hashable, Sendable {
  case pending = "PENDING"
  case linked = "LINKED"
  case rejected = "REJECTED"
  /// 서버가 값을 늘렸을 때
  case unknown = "UNKNOWN"
}

extension PastRequestStatus: Decodable {
  init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = PastRequestStatus(rawValue: text) ?? .unknown
  }
}

/// 개인 기록에서 고른 조직(`{id, name}`, 지워졌으면 null)
nonisolated struct PersonalOrganization: Decodable, Hashable, Sendable {
  let id: String
  let name: String
}

/// 개인 기록이 적은 값(서버 `personal`, 등록 요청 응답의 항목과 같은 칸). 기간은 `yyyy-MM`이다
nonisolated struct PersonalRecordValue: Decodable, Hashable, Identifiable, Sendable {
  /// 요청 id. 고치기 · 지우기가 이것을 쓴다
  let id: String
  let name: String
  let organization: PersonalOrganization?
  /// 고른 조직이 없을 때 적은 조직 이름(고른 조직이 있어도 그때 이름이 남아 있을 수 있다)
  let organizationName: String?
  /// 프로그램 종류(`BOOTCAMP` 같은 서버 열거 값, 글과 아이콘은 `ProgramKind`)
  let kind: String
  let from: YearMonth?
  /// nil이면 아직 하는 중
  let to: YearMonth?
  let url: String?
  let completed: Bool
  let requestStatus: PastRequestStatus?
  /// 반려한 까닭(운영자가 적었을 때만)
  let reason: String?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    organization = try? container.decodeIfPresent(PersonalOrganization.self, forKey: .organization)
    organizationName = try container.decodeIfPresent(String.self, forKey: .organizationName)
    kind = try container.decodeIfPresent(String.self, forKey: .kind) ?? "OTHER"
    from = try container.decodeIfPresent(String.self, forKey: .from).flatMap {
      YearMonth(apiValue: $0)
    }
    to = try container.decodeIfPresent(String.self, forKey: .to).flatMap { YearMonth(apiValue: $0) }
    url = try container.decodeIfPresent(String.self, forKey: .url)
    completed = try container.decodeIfPresent(Bool.self, forKey: .completed) ?? false
    // 등록 요청 응답은 `status`, 개인 기록은 `requestStatus`로 싣는다
    requestStatus =
      try container.decodeIfPresent(PastRequestStatus.self, forKey: .requestStatus)
      ?? container.decodeIfPresent(PastRequestStatus.self, forKey: .status)
    reason = try container.decodeIfPresent(String.self, forKey: .reason)
  }

  init(
    id: String, name: String, organization: PersonalOrganization?, organizationName: String?,
    kind: String, from: YearMonth?, to: YearMonth?, url: String?, completed: Bool,
    requestStatus: PastRequestStatus?, reason: String?
  ) {
    self.id = id
    self.name = name
    self.organization = organization
    self.organizationName = organizationName
    self.kind = kind
    self.from = from
    self.to = to
    self.url = url
    self.completed = completed
    self.requestStatus = requestStatus
    self.reason = reason
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, organization, organizationName, kind, from, to, url, completed
    case requestStatus, status, reason
  }
}

/// 개인 기록 한 줄(내 활동 목록 · 프로필 활동 기록). 상태 · 날짜는 활동 줄과 같은 규칙으로 서버가 정한다:
/// 기간이 끝났으면 `ENDED`, 시작했으면 `PARTICIPATING`, 아니면 `WAITING`
nonisolated struct PersonalRecord: Decodable, Hashable, Identifiable, Sendable {
  let value: PersonalRecordValue
  let status: MyActivityStatus?
  /// 참여 이력의 날짜(시작 달 1일)
  let date: CalendarDay
  /// 수료했다고 적었으면 `SELF`
  let completion: MyCompletion?

  var id: String { value.id }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    value = try container.decode(PersonalRecordValue.self, forKey: .personal)
    status = try container.decodeIfPresent(MyActivityStatus.self, forKey: .status)
    let dateText = try container.decode(String.self, forKey: .date)
    guard let date = CalendarDay(isoDate: dateText) else {
      throw DecodingError.dataCorruptedError(
        forKey: .date, in: container, debugDescription: "yyyy-MM-dd 날짜가 아닙니다: \(dateText)")
    }
    self.date = date
    completion = try container.decodeIfPresent(MyCompletion.self, forKey: .completion)
  }

  private enum CodingKeys: String, CodingKey {
    case personal, status, date, completion
  }
}

/// 내 활동 목록의 한 줄: 활동 줄 또는 개인 기록. 서버가 `kind`로 가른다(`ACTIVITY` · `PERSONAL`)
nonisolated enum MyActivityEntry: Decodable, Hashable, Identifiable, Sendable {
  case activity(MyActivity)
  case personal(PersonalRecord)

  var id: String {
    switch self {
    case .activity(let item): "activity-\(item.id)"
    case .personal(let record): "personal-\(record.id)"
    }
  }

  var activity: MyActivity? {
    if case .activity(let item) = self { item } else { nil }
  }

  var personal: PersonalRecord? {
    if case .personal(let record) = self { record } else { nil }
  }

  /// 참여 이력의 날짜
  var date: CalendarDay {
    switch self {
    case .activity(let item): item.date
    case .personal(let record): record.date
    }
  }

  /// 화면 상태. 프로필의 두 섹션(참여 중 · 지난 활동)이 가른다
  var status: MyActivityStatus? {
    switch self {
    case .activity(let item): item.status
    case .personal(let record): record.status
    }
  }

  init(from decoder: any Decoder) throws {
    let probe = try Probe(from: decoder)
    if probe.kind == "PERSONAL" || probe.hasPersonal {
      self = .personal(try PersonalRecord(from: decoder))
    } else {
      self = .activity(try MyActivity(from: decoder))
    }
  }

  private struct Probe: Decodable {
    let kind: String?
    let hasPersonal: Bool

    init(from decoder: any Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      kind = try container.decodeIfPresent(String.self, forKey: .kind)
      hasPersonal = (try? container.decodeNil(forKey: .personal)) == false
    }

    private enum CodingKeys: String, CodingKey {
      case kind, personal
    }
  }
}
