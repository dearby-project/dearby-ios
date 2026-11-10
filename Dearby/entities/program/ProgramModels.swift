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
  let organization: ProgramOrganization
  /// 활동 개수(프로그램 화면의 개수 줄에 쓴다). 응답에 없으면 nil
  let activityCounts: ActivityCounts?
  /// 최근 활동 날짜 `yyyy-MM-dd`. 활동이 없으면 nil
  let latestActivityDate: String?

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
    organization = try container.decode(ProgramOrganization.self, forKey: .organization)
    activityCounts = try container.decodeIfPresent(ActivityCounts.self, forKey: .activityCounts)
    latestActivityDate = try container.decodeIfPresent(String.self, forKey: .latestActivityDate)
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, kind, mode, description, brandColor, cover, logo, websiteUrl, tags, organization,
      activityCounts, latestActivityDate
  }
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

/// 프로그램을 여는 조직. `logoUrl`은 "보여 줄 로고"다(없으면 상위 조직의 것이 이어진다, 서버 organization.md "로고 이어 쓰기")
nonisolated struct ProgramOrganization: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let logoUrl: String?
  let brandColor: String?
  /// 로고가 없을 때 썸네일에 쓰는 한 글자
  let initial: String?
  /// 상위 조직 사슬(최상위가 맨 앞). 최상위 조직이면 빈 목록
  let ancestors: [OrganizationSummary]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    logoUrl = try container.decodeIfPresent(String.self, forKey: .logoUrl)
    brandColor = try container.decodeIfPresent(String.self, forKey: .brandColor)
    initial = try container.decodeIfPresent(String.self, forKey: .initial)
    ancestors = try container.decodeIfPresent([OrganizationSummary].self, forKey: .ancestors) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, logoUrl, brandColor, initial, ancestors
  }
}

/// 조직 요약 다섯 칸(서버 organization.md "요약")
nonisolated struct OrganizationSummary: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let logoUrl: String?
  let brandColor: String?
  let initial: String?
}

/// 프로그램의 활동 개수: 지금 모집 중 · 모집 예정 · 그 밖(지난 3년)
nonisolated struct ActivityCounts: Decodable, Hashable, Sendable {
  let open: Int
  let upcoming: Int
  let closed: Int
}
