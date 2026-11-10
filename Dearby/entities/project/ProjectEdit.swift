import Foundation

// 프로젝트 만들기 · 고치기(서버 project.md "만들기·고치기 본문")의 폼 값, 요청 본문, 입력 규칙.
// 고치기는 폼 하나를 통째로 보낸다(본문에서 빠진 관련 앱 · 저장소는 서버가 지운다). 역할 · 확인 · 기여 수 · 출처는 서버가 정한다

/// 서버 규칙의 상한(서버 project.md)
nonisolated enum ProjectLimits {
  static let name = 100
  static let appName = 200
  static let appURL = 1000
  /// 한 사용자의 프로젝트
  static let projects = 20
  /// 한 프로젝트의 관련 앱 · 저장소
  static let items = 10
}

nonisolated struct ProjectBody: Encodable, Equatable, Sendable {
  nonisolated struct App: Encodable, Equatable, Sendable {
    let url: String
    /// Google Play · 웹과 App Store에서 찾지 못한 앱은 필수다. 고치기에서도 저장된 이름을 늘 보낸다
    let name: String
  }

  nonisolated struct Repository: Encodable, Equatable, Sendable {
    let fullName: String
  }

  let name: String
  let from: String
  /// 없으면(키를 보내지 않음) 진행 중
  let to: String?
  let relatedApps: [App]
  let gitHubRepositories: [Repository]
}

/// 프로젝트 시트의 입력 값
nonisolated struct ProjectDraft: Equatable, Sendable {
  var name: String
  var from: YearMonth
  /// nil이면 진행 중
  var to: YearMonth?
  var relatedApps: [RelatedApp]
  var repositories: [GitHubRepository]

  /// 새 프로젝트: 시작은 이번 달, 끝은 진행 중
  init(now: Date = .now) {
    name = ""
    from = .current(now: now)
    to = nil
    relatedApps = []
    repositories = []
  }

  /// 고치기: 저장된 값에서 시작한다
  init(_ project: Project) {
    name = project.name
    from = YearMonth(apiValue: project.from) ?? .current()
    to = project.to.flatMap { YearMonth(apiValue: $0) }
    relatedApps = project.relatedApps
    repositories = project.gitHubRepositories
  }

  var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// 끝이 시작보다 앞서 있다(서버: 같은 달은 되고 앞서면 400)
  var isBackwards: Bool {
    if let to { to < from } else { false }
  }

  var isValid: Bool { !trimmedName.isEmpty && !isBackwards }

  var body: ProjectBody {
    ProjectBody(
      name: trimmedName, from: from.apiValue, to: to?.apiValue,
      relatedApps: relatedApps.map { ProjectBody.App(url: $0.url, name: $0.name) },
      gitHubRepositories: repositories.map { ProjectBody.Repository(fullName: $0.fullName) })
  }
}

nonisolated enum ProjectInput {
  /// 서버 `GitHubRepository.FULL_NAME_PATTERN`과 같은 규칙: 소유자는 영문 · 숫자로 시작하고 영문 · 숫자 · `_` · `-`로 39자까지,
  /// 저장소는 영문 · 숫자 · `.` · `_` · `-`로 100자까지(`.`과 `..`은 안 된다)
  static func isRepositoryName(_ text: String) -> Bool {
    text.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9_-]{0,38}\/(?!\.{1,2}$)[A-Za-z0-9._-]{1,100}/) != nil
  }

  /// 같은 저장소는 대소문자를 무시하고 한 번만 넣는다
  static func isRepositoryAdded(_ name: String, in names: [String]) -> Bool {
    names.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
  }

  /// 같은 App Store 앱인지는 주소 글자가 아니라 앱 번호로 본다(콘솔에서 받은 주소는 나라가 없다)
  private static func appStoreID(_ url: String) -> String? {
    url.firstMatch(of: /^https:\/\/apps\.apple\.com\/(?:.*\/)?id(\d+)/).map { String($0.output.1) }
  }

  /// 이미 넣은 앱(`added`, 서버가 저장하는 모양의 주소)에 같은 앱이 있는지. App Store 주소끼리는 앱 번호로, 그 밖은 주소 그대로 견준다
  static func isAppAdded(_ url: String, in added: [String]) -> Bool {
    let id = appStoreID(url)
    return added.contains { $0 == url || (id != nil && appStoreID($0) == id) }
  }
}
