import Foundation

// 받은 명함 · 건네기 응답 모델(서버 card-exchange.md). 받은 사람이 보는 것은 사본이 아니라 건넨 사람의 지금 프로필에서
// 명함에 담긴 항목이다. 받지 못한 항목은 비어 있는 것과 구분되지 않는다(null · 빈 배열)

/// 늘 보이는 것(핸들 · 닉네임 · 사진): QR을 찍은 사람, 건넨 명함의 받은 사람
nonisolated struct CardPerson: Decodable, Hashable, Sendable {
  let handle: String
  let name: String
  let imageUrl: String?
}

/// 만난 활동. 서버는 활동 요약을 통째로 주지만 화면은 이름만 쓰므로 그 칸만 읽는다(요약의 다른 칸이 바뀌어도 받은 명함이 깨지지 않게)
nonisolated struct MetActivity: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let programName: String?

  init(id: String, name: String, programName: String?) {
    self.id = id
    self.name = name
    self.programName = programName
  }

  init(_ activity: ActivitySummary) {
    self.init(id: activity.id, name: activity.name, programName: activity.program.name)
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decodeIfPresent(String.self, forKey: .name) ?? ""
    programName = (try? container.decodeIfPresent(ProgramName.self, forKey: .program))?.name
  }

  /// `프로그램 · 활동`. 프로그램 이름을 모르면 활동 이름만
  var title: String {
    [programName, name].compactMap { $0.flatMap { $0.isEmpty ? nil : $0 } }
      .joined(separator: " · ")
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, program
  }

  private struct ProgramName: Decodable {
    let name: String?
  }
}

/// 받은 명함의 활동 기록 한 줄. `selfRecorded`는 주최 측이 승인한 신청이 아니라 본인이 남긴 기록이다(화면의 "본인이 기록함").
/// 목록에 없는 지난 활동의 개인 기록(`kind: PERSONAL`, 서버 card-exchange.md "지난 활동 추가")은 `activity`가 null이고 `personal`에 값이 있다
nonisolated struct ReceivedActivityRecord: Decodable, Hashable, Identifiable, Sendable {
  let activity: MetActivity?
  let personal: PersonalRecordValue?
  let selfRecorded: Bool
  /// 수료 표시(서버 card-exchange.md, 2026-11-17). 수료가 아니면 nil. `SELF`면 본인이 남긴 수료다
  let completion: MyCompletion?

  var id: String { activity?.id ?? personal.map { "personal-\($0.id)" } ?? "" }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activity = try? container.decodeIfPresent(MetActivity.self, forKey: .activity)
    personal = try? container.decodeIfPresent(PersonalRecordValue.self, forKey: .personal)
    selfRecorded = try container.decodeIfPresent(Bool.self, forKey: .selfRecorded) ?? false
    completion = try container.decodeIfPresent(MyCompletion.self, forKey: .completion)
  }

  private enum CodingKeys: String, CodingKey {
    case activity, personal, selfRecorded, completion
  }
}

/// 건넨 사람의 지금 프로필에서 나에게 보이는 것: 공개용 프로필의 칸에 건넨 명함의 항목을 합치고 명함으로만 건네는 네 칸을 더했다.
/// 목록의 한 줄에는 `handle` · `name` · `imageUrl` · `realName` · `employmentStatus` · `currentJobs`만 오므로 나머지는 없으면 빈 값으로 읽는다
nonisolated struct ReceivedProfile: ProfileContent, Decodable, Equatable, Sendable {
  let handle: String
  let name: String
  let imageUrl: String?
  let realName: String?
  let employmentStatus: String?
  let currentJobs: [CurrentJob]
  let desiredJobs: [ClassificationRef]
  let jobSeeking: Bool?
  let bio: String?
  let socialLinks: [SocialLink]
  let links: [ProfileLink]
  let contacts: [Contact]
  let participatingActivities: [ReceivedActivityRecord]
  let pastActivities: [ReceivedActivityRecord]
  let projects: [Project]

  init(
    handle: String, name: String, imageUrl: String? = nil, realName: String? = nil,
    employmentStatus: String? = nil, currentJobs: [CurrentJob] = [],
    desiredJobs: [ClassificationRef] = [], jobSeeking: Bool? = nil, bio: String? = nil,
    socialLinks: [SocialLink] = [], links: [ProfileLink] = [], contacts: [Contact] = [],
    participatingActivities: [ReceivedActivityRecord] = [],
    pastActivities: [ReceivedActivityRecord] = [], projects: [Project] = []
  ) {
    self.handle = handle
    self.name = name
    self.imageUrl = imageUrl
    self.realName = realName
    self.employmentStatus = employmentStatus
    self.currentJobs = currentJobs
    self.desiredJobs = desiredJobs
    self.jobSeeking = jobSeeking
    self.bio = bio
    self.socialLinks = socialLinks
    self.links = links
    self.contacts = contacts
    self.participatingActivities = participatingActivities
    self.pastActivities = pastActivities
    self.projects = projects
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    func list<Item: Decodable>(_ key: CodingKeys) throws -> [Item] {
      try container.decodeIfPresent([Item].self, forKey: key) ?? []
    }
    handle = try container.decode(String.self, forKey: .handle)
    name = try container.decode(String.self, forKey: .name)
    imageUrl = try container.decodeIfPresent(String.self, forKey: .imageUrl)
    realName = try container.decodeIfPresent(String.self, forKey: .realName)
    employmentStatus = try container.decodeIfPresent(String.self, forKey: .employmentStatus)
    currentJobs = try list(.currentJobs)
    desiredJobs = try list(.desiredJobs)
    jobSeeking = try container.decodeIfPresent(Bool.self, forKey: .jobSeeking)
    bio = try container.decodeIfPresent(String.self, forKey: .bio)
    socialLinks = try list(.socialLinks)
    links = try list(.links)
    contacts = try list(.contacts)
    participatingActivities = try list(.participatingActivities)
    pastActivities = try list(.pastActivities)
    projects = try list(.projects)
  }

  private enum CodingKeys: String, CodingKey {
    case handle, name, imageUrl, realName, employmentStatus, currentJobs, desiredJobs, jobSeeking
    case bio, socialLinks, links, contacts, participatingActivities, pastActivities, projects
  }
}

/// 내가 그 사람에게 지금 건넨 내 명함(받은 명함의 `givenCard`). 나에게만 온다
nonisolated struct GivenCardInfo: Decodable, Equatable, Sendable {
  /// 건넨 기록의 id. 이것으로 바꾸고 거둔다
  let id: String
  let cardId: String?
  /// 건넨 내 명함의 이름
  let cardName: String?
}

/// 받은 명함(연락처함의 한 줄이자 하나 보기). `id`는 건넨 기록의 id라 다시 교환해도 그대로다
nonisolated struct ReceivedCard: Decodable, Identifiable, Equatable, Sendable {
  let id: String
  /// 처음 교환한(만난) 시각. 같은 사람과 다시 교환해도 바뀌지 않는다
  let metAt: Date
  /// 만난 활동. 활동 밖에서 교환했거나 그 활동이 지워졌으면 nil. 받은 사람이 고칠 수 있다
  let activity: MetActivity?
  /// 내 메모(본인만 본다)
  let memo: String?
  let profile: ReceivedProfile
  /// 내가 이 사람에게 건넨 내 명함. 건넨 적이 없거나 거뒀으면 nil이고 화면은 "나도 명함 주기"를 보인다
  let givenCard: GivenCardInfo?

  init(
    id: String, metAt: Date, activity: MetActivity?, memo: String?, profile: ReceivedProfile,
    givenCard: GivenCardInfo? = nil
  ) {
    self.givenCard = givenCard
    self.id = id
    self.metAt = metAt
    self.activity = activity
    self.memo = memo
    self.profile = profile
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    metAt = try container.decode(Date.self, forKey: .metAt)
    // 만난 활동의 모양이 달라도 받은 명함은 읽는다
    activity = try? container.decodeIfPresent(MetActivity.self, forKey: .activity)
    memo = try container.decodeIfPresent(String.self, forKey: .memo)
    profile = try container.decode(ReceivedProfile.self, forKey: .profile)
    givenCard = try? container.decodeIfPresent(GivenCardInfo.self, forKey: .givenCard)
  }

  private enum CodingKeys: String, CodingKey {
    case id, metAt, activity, memo, profile, givenCard
  }
}

/// `GET /v1/received-cards`의 응답(쪽 나누기 없음, 처음 만난 때가 최근인 순)
nonisolated struct ReceivedCardList: Decodable, Sendable {
  let items: [ReceivedCard]
}

/// 받은 명함 고치기(`PATCH /v1/received-cards/{id}`) 본문. 뺀 칸은 그대로다.
/// `memo`는 빈 문자열이면 비우고, `activityId`의 `.some(nil)`은 null을 보내 만난 활동을 뗀다
nonisolated struct ReceivedCardPatch: Encodable, Sendable {
  var memo: String?
  var activityId: String??
}

nonisolated enum ReceivedCardLabels {
  /// 만난 날짜(서울 달력): `11월 16일 (월)`, 올해가 아니면 연도를 붙인다
  static func metDay(_ date: Date, now: Date = .now) -> String {
    CalendarDay.today(now: date).text(.parenthesized, today: CalendarDay.today(now: now))
  }

  /// 목록 줄의 만난 곳: `11월 16일 (월) · 테크 컨퍼런스 2026`
  static func metLine(_ card: ReceivedCard, now: Date = .now) -> String {
    [metDay(card.metAt, now: now), card.activity?.title]
      .compactMap { $0.flatMap { $0.isEmpty ? nil : $0 } }
      .joined(separator: " · ")
  }
}
