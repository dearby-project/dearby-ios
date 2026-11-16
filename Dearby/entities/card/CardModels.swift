import Foundation

// 명함 응답 · 요청 모델(서버 card.md). 명함은 프로필 항목 가운데 건넬 것을 골라 묶은 것이고 값이 아니라 "어느 항목인지"만 담는다

/// 명함에 담은 항목 하나. `kind`는 문자열로 받아 서버가 종류를 늘려도 명함 전체가 깨지지 않게 한다.
/// `ref`는 여러 개일 수 있는 종류에서 어느 것인지(하나뿐인 종류는 nil이고 보낼 때 칸을 뺀다)
nonisolated struct CardItem: Codable, Hashable, Sendable {
  let kind: String
  let ref: String?

  init(_ kind: CardItemKind, ref: String? = nil) {
    self.kind = kind.rawValue
    self.ref = ref
  }

  /// 같은 항목인지 가르는 열쇠. id로 가리키는 종류(현직업 · 프로젝트)는 서버가 소문자로 견준다
  var key: String {
    let comparesLowercased =
      kind == CardItemKind.currentJob.rawValue || kind == CardItemKind.project.rawValue
    return "\(kind)|\((comparesLowercased ? ref?.lowercased() : ref) ?? "")"
  }
}

/// 명함에 담을 수 있는 항목의 종류(서버 card.md "항목")
nonisolated enum CardItemKind: String, Sendable {
  case realName = "REAL_NAME"
  case employmentStatus = "EMPLOYMENT_STATUS"
  case currentJob = "CURRENT_JOB"
  case desiredJobs = "DESIRED_JOBS"
  case jobSeeking = "JOB_SEEKING"
  case bio = "BIO"
  case socialLink = "SOCIAL_LINK"
  case link = "LINK"
  case contact = "CONTACT"
  case participatingActivities = "PARTICIPATING_ACTIVITIES"
  case pastActivities = "PAST_ACTIVITIES"
  case project = "PROJECT"
}

/// 내 명함 한 장. 이름과 장수는 주인만 본다
nonisolated struct ProfileCard: Decodable, Identifiable, Hashable, Sendable {
  let id: String
  let name: String
  /// 기본 명함. 한 사람에게 늘 하나다
  let isDefault: Bool
  /// 지금 프로필에 있는 항목만 온다(순서는 서버가 정한다)
  let items: [CardItem]

  init(id: String, name: String, isDefault: Bool, items: [CardItem]) {
    self.id = id
    self.name = name
    self.isDefault = isDefault
    self.items = items
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
    items = try container.decodeIfPresent([CardItem].self, forKey: .items) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, items
    case isDefault = "default"
  }
}

/// `GET /v1/cards/me`의 응답. 기본 명함이 맨 앞이고 늘 한 장 이상이다
nonisolated struct ProfileCardList: Decodable, Sendable {
  let items: [ProfileCard]
}

/// 만들기(`POST /v1/cards`) · 고치기(`PATCH /v1/cards/{id}`) 본문. nil인 칸은 보내지 않는다(= 그대로).
/// `items`는 통째로 바뀐다
nonisolated struct CardBody: Encodable, Equatable, Sendable {
  var name: String?
  var items: [CardItem]?
  var isDefault: Bool?

  private enum CodingKeys: String, CodingKey {
    case name, items
    case isDefault = "default"
  }
}

/// 서버 규칙의 값(서버 card.md)
nonisolated enum CardLimits {
  /// 기본 명함을 넣어 5장까지
  static let cards = 5
  static let name = 30
  /// 받은 명함의 메모
  static let memo = 300
}

/// 지울 때 이 명함을 받은 사람들에게 무엇을 보일지(서버 card.md "지우기")
nonisolated enum CardDeletionChoice: Sendable {
  /// 건넨 기록이 없을 때. 있으면 409 `CARD_IN_USE`
  case none
  /// 내 다른 명함으로 바꾼 뒤 지운다
  case moveTo(String)
  /// 거둔 뒤 지운다
  case revoke
}
