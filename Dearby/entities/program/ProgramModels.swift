import Foundation

/// 프로그램(서버 program.md "프로그램"). 활동 응답의 `program`이 이 모양 그대로 실린다.
/// 열거 값(`kind` · `mode`)은 문자열로 받아 서버가 종류를 늘려도 목록 전체가 깨지지 않게 한다
nonisolated struct Program: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  /// `BOOTCAMP` · `CONFERENCE` 같은 종류. 글과 아이콘은 `ProgramKind`
  let kind: String
  /// 종류가 속한 목록: `PROGRAM` · `EVENT`
  let mode: String?
  /// 한 줄 설명
  let description: String?
  /// 브랜드 색 `#RRGGBB`
  let brandColor: String?
  let cover: ProgramImage?
  let logo: ProgramImage?
  let websiteUrl: String?
  let tags: [ProgramTag]
  /// 조직이 연 프로그램의 주최 조직. 사용자가 직접 연 프로그램은 없다(nil)
  let organization: Organization?
  /// 주최자. 사용자가 연 프로그램에서 주최 줄에 쓴다(없거나 모양이 달라도 프로그램 전체는 읽는다)
  let host: ProgramHost?
  /// 활동 개수(프로그램 화면의 개수 줄에 쓴다). 응답에 없으면 nil
  let activityCounts: ActivityCounts?
  /// 최근 활동 날짜 `yyyy-MM-dd`. 활동이 없으면 nil
  let latestActivityDate: String?
  /// 팔로워 수(서버 follow.md). 프로그램 페이지 한 건(`GET /v1/programs/{id}`)에만 온다
  var followerCount: Int?
  /// 내가 팔로우했는지. 비로그인이면 `nil`(페이지 한 건에만 온다)
  var following: Bool?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    kind = try container.decode(String.self, forKey: .kind)
    mode = try container.decodeIfPresent(String.self, forKey: .mode)
    description = try container.decodeIfPresent(String.self, forKey: .description)
    brandColor = try container.decodeIfPresent(String.self, forKey: .brandColor)
    cover = try container.decodeIfPresent(ProgramImage.self, forKey: .cover)
    logo = try container.decodeIfPresent(ProgramImage.self, forKey: .logo)
    websiteUrl = try container.decodeIfPresent(String.self, forKey: .websiteUrl)
    tags = try container.decodeIfPresent([ProgramTag].self, forKey: .tags) ?? []
    organization = try container.decodeIfPresent(Organization.self, forKey: .organization)
    host = try? container.decodeIfPresent(ProgramHost.self, forKey: .host)
    activityCounts = try container.decodeIfPresent(ActivityCounts.self, forKey: .activityCounts)
    latestActivityDate = try container.decodeIfPresent(String.self, forKey: .latestActivityDate)
    followerCount = try container.decodeIfPresent(Int.self, forKey: .followerCount)
    following = try container.decodeIfPresent(Bool.self, forKey: .following)
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, kind, mode, description, brandColor, cover, logo, websiteUrl, tags, organization,
      host,
      activityCounts, latestActivityDate, followerCount, following
  }
}

nonisolated extension Program {
  /// 주최 줄에 쓰는 이름: 조직 → 주최자. 둘 다 없으면 nil이고 주최 줄을 숨긴다
  var hostName: String? {
    (organization?.name ?? host?.name).flatMap { $0.isEmpty ? nil : $0 }
  }
}

/// 프로그램의 주최자(서버 program.md "여는 쪽(host)"). 조직이 열면 그 조직의 요약이고 사용자가 열면 그 사용자다.
/// `type`(`ORGANIZATION` · `USER`)은 앱이 가르지 않아 읽지 않는다. 사용자의 `logoUrl`은 프로필 이미지다
nonisolated struct ProgramHost: Decodable, Hashable, Sendable {
  let name: String?
  let logoUrl: String?
  let brandColor: String?
  let initial: String?
  let handle: String?
}

/// 커버 · 로고 이미지. 크기는 저해상도 이미지를 가릴 때 쓴다
nonisolated struct ProgramImage: Decodable, Hashable, Sendable {
  let url: String
  let width: Int?
  let height: Int?
}

nonisolated struct ProgramTag: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
}

/// 프로그램의 활동 개수: 지금 모집 중 · 모집 예정 · 그 밖(지난 3년)
nonisolated struct ActivityCounts: Decodable, Hashable, Sendable {
  let open: Int
  let upcoming: Int
  let closed: Int
}

/// `GET /v1/organizations/{id}/programs`의 한 쪽. `totalCount`는 그 조직에 바로 딸린 프로그램 수,
/// `activityCounts`는 그 프로그램 전부의 활동 개수 합이다(쪽의 합이 아니다)
nonisolated struct ProgramPage: Decodable, Sendable {
  let items: [Program]
  let totalCount: Int
  let activityCounts: ActivityCounts
}
