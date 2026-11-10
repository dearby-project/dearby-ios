import Foundation

/// 프로젝트 화면의 글. 웹 `entities/project/lib/label.ts`와 같은 모양이다
nonisolated enum ProjectLabels {
  /// 작업 기간: `2025년 3월 ~ 진행 중`, 같은 해면 끝의 연도를 뺀다(`2025년 9월 ~ 11월`)
  static func period(from: String, to: String?) -> String {
    guard let start = yearMonth(from) else { return from }
    let startText = "\(start.year)년 \(start.month)월"
    guard let to else { return "\(startText) ~ 진행 중" }
    if to == from { return startText }
    guard let end = yearMonth(to) else { return startText }
    return "\(startText) ~ \(end.year == start.year ? "" : "\(end.year)년 ")\(end.month)월"
  }

  private static func yearMonth(_ text: String) -> (year: Int, month: Int)? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    return parts.count == 2 ? (parts[0], parts[1]) : nil
  }

  /// 관련 앱의 보조 줄: `iOS · App Store`, `웹 · 서비스`
  static func appKind(_ app: RelatedApp) -> String {
    let platform =
      switch app.appPlatform {
      case "IOS": "iOS"
      case "ANDROID": "Android"
      case "WEB": "웹"
      default: app.appPlatform
      }
    let link =
      switch app.appLinkType {
      case "APP_STORE": "App Store"
      case "GOOGLE_PLAY": "Google Play"
      case "WEB": "서비스"
      default: app.appLinkType
      }
    return "\(platform) · \(link)"
  }

  /// 저장소 줄의 역할(시안 ㉙-u7 `소유자 · 확인됨`). 서버가 GitHub 기록으로 확인한 역할만 확인됨을 붙이고,
  /// 확인되지 않은 역할(사용자가 고르던 때의 옛 값)은 역할만 보인다. 역할이 없거나 모르는 값이면 nil(줄 없음)
  static func role(of repository: GitHubRepository) -> String? {
    let role =
      switch repository.repositoryRole {
      case "OWNER": "소유자"
      case "CONTRIBUTOR": "기여자"
      default: nil as String?
      }
    guard let role else { return nil }
    return repository.verified ? "\(role) · 확인됨" : role
  }

  /// 기여 수 한 줄: `내 커밋 128 · PR 12 · 이슈 5 · 11월 10일 기준`. 얻지 못한 칸(nil)은 빼고 0은 보인다.
  /// 셋 다 없으면 nil. 센 시각은 해가 다르면 연도부터 쓴다
  static func contribution(
    of repository: GitHubRepository, now: Date = .now, calendar: Calendar = .current
  ) -> String? {
    let counts = [
      repository.commitCount.map { "커밋 \($0)" },
      repository.pullRequestCount.map { "PR \($0)" },
      repository.issueCount.map { "이슈 \($0)" },
    ].compactMap { $0 }
    guard !counts.isEmpty else { return nil }
    var parts = counts
    if let countedAt = repository.countedAt {
      let day = calendar.dateComponents([.year, .month, .day], from: countedAt)
      let sameYear = day.year == calendar.component(.year, from: now)
      parts.append("\(sameYear ? "" : "\(day.year ?? 0)년 ")\(day.month ?? 0)월 \(day.day ?? 0)일 기준")
    }
    return "내 " + parts.joined(separator: " · ")
  }

  /// 아이콘이 없는 앱의 첫 글자
  static func initial(of name: String) -> String {
    name.first.map(String.init) ?? ""
  }

  /// 관련 앱 줄을 화면 읽기가 읽는 말: `모아 가계부, iOS · App Store, 출시, 직접 입력`
  static func accessibilityName(of app: RelatedApp) -> String {
    var parts = [app.name, appKind(app)]
    if app.released == true { parts.append("출시") }
    if app.appSource == "LINK" { parts.append("직접 입력") }
    return parts.joined(separator: ", ")
  }

  /// 저장소 줄을 화면 읽기가 읽는 말: `doyun/moa-ios, 소유자 · 확인됨, 내 커밋 128 · PR 12`
  static func accessibilityName(of repository: GitHubRepository) -> String {
    [repository.fullName, role(of: repository), contribution(of: repository)]
      .compactMap { $0 }.joined(separator: ", ")
  }
}
