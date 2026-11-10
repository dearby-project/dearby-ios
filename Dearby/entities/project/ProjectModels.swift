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
  /// App Store가 준 아이콘의 원격 주소. 그 밖은 null(화면은 이름 첫 글자)
  let iconUrl: String?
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
