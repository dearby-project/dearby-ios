import Foundation

/// 내 공유 상태(`GET · PUT · DELETE /v1/my-activities/{activityId}/contact-share`, 서버 contact-share.md "내 공유 상태")
nonisolated struct MyContactShare: Decodable, Equatable, Sendable {
  /// 호스트가 이 활동에서 참가자 목록을 켰는지
  let enabled: Bool
  /// 내가 확정된 참가자인지(앱 신청은 승인, 바깥 신청은 본인 기록의 합격)
  let participant: Bool
  /// 목록에 나 보이기를 켰는지
  let shown: Bool
  /// 이날(서울)부터 목록이 닫힌다. 활동의 끝을 모르면 nil이고 닫지 않는다
  let closesOn: CalendarDay?
  /// 목록이 이미 닫혔는지
  let closed: Bool
  /// "처음 들어가면 묻기"를 이미 물었는지(켜기 · 끄기 · `PATCH {asked: true}`가 남긴다. 기기를 바꿔도 다시 묻지 않는다)
  let asked: Bool

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
    participant = try container.decodeIfPresent(Bool.self, forKey: .participant) ?? false
    shown = try container.decodeIfPresent(Bool.self, forKey: .shown) ?? false
    closesOn = try container.decodeIfPresent(String.self, forKey: .closesOn).flatMap {
      CalendarDay(isoDate: $0)
    }
    closed = try container.decodeIfPresent(Bool.self, forKey: .closed) ?? false
    asked = try container.decodeIfPresent(Bool.self, forKey: .asked) ?? false
  }

  private enum CodingKeys: String, CodingKey {
    case enabled, participant, shown, closesOn, closed, asked
  }

  /// 처음 들어간 확정된 참가자에게 켤지 한 번 물을지(서버 contact-share.md "처음 들어가면 묻기")
  var shouldAsk: Bool { enabled && participant && !closed && !shown && !asked }

  /// 활동 상세에 `참가자` 줄을 둘지: 호스트가 켰고 내가 확정된 참가자다
  var opensList: Bool { enabled && participant }
}

/// 참가자 목록의 한 사람(`GET /v1/activities/{id}/contact-list`의 `items`). 명함의 항목은 오지 않고 늘 보이는 것만 온다
nonisolated struct ContactListItem: Decodable, Identifiable, Hashable, Sendable {
  let handle: String
  let name: String
  let imageUrl: String?
  /// 바깥 신청 활동이라 참가가 본인 기록이다(Dearby가 확인하지 않음)
  let selfRecorded: Bool
  /// 내가 이 사람에게 지금 건넨 기록 id(거뒀거나 없으면 nil)
  var givenCardId: String?
  /// 이 사람에게서 받은 명함 기록 id. 있으면 받은 명함 상세로 간다
  let receivedCardId: String?
  /// 지금 건넨 내 명함의 이름(나에게만 온다). `givenCardId`가 nil이면 nil
  var givenCardName: String?
  /// 공개 프로필 요약(주인이 공개로 켰을 때만): 줄마다 프로필을 따로 받지 않고 이것으로 직업 · 소개 한 줄을 그린다
  let bio: String?
  let employmentStatus: String?
  let currentJobs: [CurrentJob]
  let desiredJobs: [ClassificationRef]
  let jobSeeking: Bool?

  var id: String { handle }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    handle = try container.decode(String.self, forKey: .handle)
    name = try container.decode(String.self, forKey: .name)
    imageUrl = try container.decodeIfPresent(String.self, forKey: .imageUrl)
    selfRecorded = try container.decodeIfPresent(Bool.self, forKey: .selfRecorded) ?? false
    givenCardId = try container.decodeIfPresent(String.self, forKey: .givenCardId)
    receivedCardId = try container.decodeIfPresent(String.self, forKey: .receivedCardId)
    givenCardName = try container.decodeIfPresent(String.self, forKey: .givenCardName)
    bio = try container.decodeIfPresent(String.self, forKey: .bio)
    employmentStatus = try container.decodeIfPresent(String.self, forKey: .employmentStatus)
    currentJobs = try container.decodeIfPresent([CurrentJob].self, forKey: .currentJobs) ?? []
    desiredJobs =
      try container.decodeIfPresent([ClassificationRef].self, forKey: .desiredJobs) ?? []
    jobSeeking = try container.decodeIfPresent(Bool.self, forKey: .jobSeeking)
  }

  private enum CodingKeys: String, CodingKey {
    case handle, name, imageUrl, selfRecorded, givenCardId, receivedCardId, givenCardName, bio,
      employmentStatus, currentJobs, desiredJobs, jobSeeking
  }

  /// 줄의 공개 프로필 요약 한 줄: 직업 요약, 없으면 소개의 첫 줄
  var summary: String? {
    let profile = PublicProfile(
      handle: handle, name: name, employmentStatus: employmentStatus, currentJobs: currentJobs,
      desiredJobs: desiredJobs, jobSeeking: jobSeeking, bio: bio, socialLinks: [], links: [],
      contacts: [], imageUrl: imageUrl)
    if let job = ProfileJobText.summary(for: profile) { return job }
    return bio?.split(separator: "\n").first.map(String.init)
  }
}

/// 처음 들어가면 묻기에 "나중에"로 답했다(`PATCH …/contact-share`)
nonisolated struct ContactShareAskedBody: Encodable, Sendable {
  let asked = true
}

nonisolated struct ContactList: Decodable, Sendable {
  let items: [ContactListItem]
}

/// 목록에서 명함 건네기(`POST /v1/activities/{id}/card-gifts`). `cardId`를 빼면 서버가 먼저 골라 둘 명함을 건넨다
nonisolated struct CardGiftBody: Encodable, Sendable {
  let handle: String
  let cardId: String?
}
