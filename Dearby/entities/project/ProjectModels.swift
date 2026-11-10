import Foundation

/// 내 프로젝트(`GET /v1/projects/me`의 한 항목, 서버 project.md "프로젝트").
/// 열거 값은 문자열로 받아 서버가 종류를 늘려도 목록 전체가 깨지지 않게 하고, 모르는 값은 화면에서 그대로 보인다
nonisolated struct Project: Decodable, Identifiable, Equatable, Sendable {
  let id: String
  let name: String
  /// 작업 기간의 시작 · 끝 연 · 월(`2025-03`). 끝이 없으면 진행 중
  let from: String
  let to: String?
  let relatedApps: [RelatedApp]
  let gitHubRepositories: [GitHubRepository]
}

nonisolated struct RelatedApp: Decodable, Equatable, Sendable {
  /// `APP_STORE` · `GOOGLE_PLAY` · `WEB`
  let appLinkType: String
  /// `IOS` · `ANDROID` · `WEB`
  let appPlatform: String
  let url: String
  let name: String
  /// 올린 아이콘이나 App Store가 준 아이콘의 원격 주소. 그 밖은 null(화면은 이름 첫 글자)
  let iconUrl: String?
  let developer: String?
  /// App Store에서 조회되면 true(출시). 그 밖은 알 수 없어 null
  let released: Bool?
  /// `LINK`(직접 입력) · `PLAY_CONSOLE` · `APP_STORE_CONNECT`. 서버가 정한다
  let appSource: String?

  init(
    appLinkType: String, appPlatform: String, url: String, name: String, iconUrl: String?,
    developer: String?, released: Bool?, appSource: String?
  ) {
    self.appLinkType = appLinkType
    self.appPlatform = appPlatform
    self.url = url
    self.name = name
    self.iconUrl = iconUrl
    self.developer = developer
    self.released = released
    self.appSource = appSource
  }

  /// 서버 코드는 `name`을 null로 둘 수 있다(문서는 늘 있다고 적는다). 없으면 주소를 이름으로 보여 목록 전체가 깨지지 않게 한다
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    appLinkType = try container.decode(String.self, forKey: .appLinkType)
    appPlatform = try container.decode(String.self, forKey: .appPlatform)
    url = try container.decode(String.self, forKey: .url)
    name =
      try container.decodeIfPresent(String.self, forKey: .name)
      ?? url.replacing(/(?i)^https?:\/\//, with: "")
    iconUrl = try container.decodeIfPresent(String.self, forKey: .iconUrl)
    developer = try container.decodeIfPresent(String.self, forKey: .developer)
    released = try container.decodeIfPresent(Bool.self, forKey: .released)
    appSource = try container.decodeIfPresent(String.self, forKey: .appSource)
  }

  private enum CodingKeys: String, CodingKey {
    case appLinkType, appPlatform, url, name, iconUrl, developer, released, appSource
  }
}

/// 프로젝트의 GitHub 저장소. 역할과 `verified` · 기여 수는 서버가 GitHub 기록으로 정한 값이다(서버 project.md "저장소의 역할" · "기여 수")
nonisolated struct GitHubRepository: Decodable, Equatable, Sendable {
  let fullName: String
  /// `OWNER` · `CONTRIBUTOR`. 서버가 정하지 못했으면 null
  let repositoryRole: String?
  let verified: Bool
  /// 연결한 GitHub 계정이 한 커밋 · 이슈 · PR 수. 세지 않았거나 얻지 못한 칸은 null이고 0은 "세어 보니 없다"다
  let commitCount: Int?
  let issueCount: Int?
  let pullRequestCount: Int?
  /// 숫자를 센 시각
  let countedAt: Date?
}

/// `GET /v1/projects/me`의 응답
nonisolated struct ProjectList: Decodable, Sendable {
  let items: [Project]
}

extension GitHubRepository {
  /// 기여 수가 하나라도 있다
  var hasAnyCount: Bool {
    commitCount != nil || issueCount != nil || pullRequestCount != nil
  }

  /// 폼에 새로 넣은 저장소. 역할 · 확인 · 기여 수는 저장할 때 서버가 정하므로 비워 둔다
  init(fullName: String) {
    self.init(
      fullName: fullName, repositoryRole: nil, verified: false, commitCount: nil,
      issueCount: nil, pullRequestCount: nil, countedAt: nil)
  }
}

/// 링크 미리 보기(`GET /v1/related-apps/preview?url=`). 저장된 관련 앱과 같은 칸이지만 App Store에서 찾지 못했거나
/// Google Play · 웹이면 `name`이 null이다. 서버가 더 주는 `firstReleasedAt`은 쓰지 않는다
nonisolated struct RelatedAppPreview: Decodable, Equatable, Sendable {
  let appLinkType: String
  let appPlatform: String
  /// 서버가 저장하는 모양으로 바꾼 주소
  let url: String
  let name: String?
  let iconUrl: String?
  let developer: String?
  let released: Bool?
  let appSource: String?

  /// 폼에 넣을 관련 앱. 서버가 이름을 주지 못했으면 사용자가 넣은 `typedName`을 쓴다
  func app(typedName: String) -> RelatedApp {
    RelatedApp(
      appLinkType: appLinkType, appPlatform: appPlatform, url: url, name: name ?? typedName,
      iconUrl: iconUrl, developer: developer, released: released, appSource: appSource)
  }
}

/// 가져올 수 있는 GitHub 저장소(`GET · POST /v1/social-links/github/repositories`의 한 항목).
/// 서버 코드는 `createdAt`을 null로 둘 수 있다(문서는 늘 있다고 적는다)
nonisolated struct GitHubRepositorySummary: Decodable, Equatable, Sendable {
  let fullName: String
  let `private`: Bool
  let owned: Bool
  let fork: Bool
  let createdAt: Date?
  let pushedAt: Date?
}

/// 저장소 목록의 한 쪽. 공개 목록(GET)은 `nextPage`가 다음 쪽 번호(마지막이면 null), 가져오기(POST)는 늘 null이고 `truncated`가 일부만 읽었다는 뜻이다
nonisolated struct GitHubRepositoryPage: Decodable, Sendable {
  let items: [GitHubRepositorySummary]
  let nextPage: Int?
  let truncated: Bool
}

/// 내 기여 수 세기 한 줄(`POST /v1/social-links/github/contributions`). `importRequired`면 볼 수 없는 저장소라 숫자가 모두 null이다
nonisolated struct ContributionCount: Decodable, Equatable, Sendable {
  let fullName: String
  let commitCount: Int?
  let issueCount: Int?
  let pullRequestCount: Int?
  let importRequired: Bool

  var hasAnyCount: Bool {
    commitCount != nil || issueCount != nil || pullRequestCount != nil
  }
}

nonisolated struct ContributionCountList: Decodable, Sendable {
  let items: [ContributionCount]
}
