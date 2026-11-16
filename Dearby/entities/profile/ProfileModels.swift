import Foundation

/// 소셜 링크 한 개(서버 profile.md "소셜 링크"). 사용자 이름만 오고 주소는 앱이 붙인다. Notion만 `url`을 쓴다.
/// `type`은 문자열로 받아 앱이 모르는 종류가 와도 프로필 전체를 읽을 수 있게 한다(화면은 아는 종류만 보인다).
/// `isPublic`은 내 프로필에만 있다(공개용 프로필 응답에는 공개 여부 칸이 없다)
nonisolated struct SocialLink: Decodable, Equatable, Sendable {
  let type: String
  let username: String?
  let url: String?
  let isPublic: Bool?

  private enum CodingKeys: String, CodingKey {
    case type, username, url
    case isPublic = "public"
  }
}

/// 사용자가 직접 넣은 링크(개인 사이트 · 블로그)
nonisolated struct ProfileLink: Decodable, Equatable, Sendable {
  let url: String
  let title: String?
  let isPublic: Bool?

  private enum CodingKeys: String, CodingKey {
    case url, title
    case isPublic = "public"
  }
}

/// 연락처 한 개(서버 profile.md "연락처"). `externalId`는 디스코드 사용자 id다.
/// `verified`는 이메일 · 전화만 true · false이고(인증을 거친 값인지) 다른 종류는 null이다
nonisolated struct Contact: Decodable, Equatable, Sendable {
  let type: String
  let value: String?
  let externalId: String?
  let isPublic: Bool?
  let verified: Bool?

  private enum CodingKeys: String, CodingKey {
    case type, value, externalId, verified
    case isPublic = "public"
  }
}

/// 프로필 머리가 보이는 칸. 내 프로필과 다른 사람 프로필이 함께 따른다
nonisolated protocol ProfileContent {
  var handle: String { get }
  var name: String { get }
  var employmentStatus: String? { get }
  var currentJobs: [CurrentJob] { get }
  var desiredJobs: [ClassificationRef] { get }
  /// 구직 중(지금 상태와 따로 켠다). 칸이 없는 서버면 `nil` = 구직 중이 아니다
  var jobSeeking: Bool? { get }
  var bio: String? { get }
  var socialLinks: [SocialLink] { get }
  var links: [ProfileLink] { get }
  var contacts: [Contact] { get }
  /// 프로필 사진의 공개 주소. 사진이 없거나 서버에 공개 주소 설정이 없으면 `nil`.
  /// 문자열로 받아 화면에서 `URL.web`으로 만든다(잘못된 주소 하나가 프로필 전체 해석을 깨지 않게)
  var imageUrl: String? { get }
}

/// 내 프로필(`GET /v1/profiles/me`). 모든 항목과 공개 여부가 온다
nonisolated struct MyProfile: ProfileContent, Decodable, Equatable, Sendable {
  let handle: String
  /// 닉네임. 누구에게나 보인다
  let name: String
  /// 실명. 본인만 보고, 명함에 담아 건넸을 때만 그 명함을 받은 사람에게 보인다. 없으면 nil
  let realName: String?
  /// 직업(지금 상태 · 현직업 · 희망 직무)을 함께 공개한다
  let jobPublic: Bool
  /// 지금 상태(`EMPLOYED` · `STUDENT` · `UNEMPLOYED` · `FREELANCE`), 비어 있으면 `nil`
  let employmentStatus: String?
  let currentJobs: [CurrentJob]
  let desiredJobs: [ClassificationRef]
  let jobSeeking: Bool?
  let bio: String?
  let bioPublic: Bool
  let socialLinks: [SocialLink]
  let links: [ProfileLink]
  let contacts: [Contact]
  /// 프로필을 만든 시각
  let joinedAt: Date
  let imageUrl: String?
}

/// 다른 사람의 교환 전 프로필(`GET /v1/profiles/{handle}`, 토큰 없이). 주인이 공개로 켠 항목만 온다
nonisolated struct PublicProfile: ProfileContent, Decodable, Equatable, Sendable {
  let handle: String
  let name: String
  let employmentStatus: String?
  let currentJobs: [CurrentJob]
  let desiredJobs: [ClassificationRef]
  let jobSeeking: Bool?
  let bio: String?
  let socialLinks: [SocialLink]
  let links: [ProfileLink]
  let contacts: [Contact]
  let imageUrl: String?
}

extension MyProfile {
  /// GitHub가 연결돼 있다(소셜 링크에 사용자 이름이 있다)
  var isGitHubConnected: Bool {
    socialLinks.contains { $0.type == "github" && !($0.username ?? "").isEmpty }
  }
}
