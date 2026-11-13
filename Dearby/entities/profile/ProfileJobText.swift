import Foundation

nonisolated extension EmploymentStatus {
  /// 화면 글자(시안). 무직의 글자(구직 중 · 쉬는 중)는 서버에서 아직 정해지지 않아(dearby-server#139) "무직"을 쓴다.
  /// 정해지면 여기만 고친다
  var label: String {
    switch self {
    case .employed: "재직"
    case .student: "학생"
    case .freelance: "프리랜서"
    case .unemployed: "무직"
    }
  }

  /// 고르는 순서(재직 · 학생 · 프리랜서 · 무직)
  static let pickerOrder: [EmploymentStatus] = [.employed, .student, .freelance, .unemployed]
}

nonisolated extension ProfileContent {
  /// 앱이 아는 지금 상태. 모르는 값이 오면 `nil`
  var knownEmploymentStatus: EmploymentStatus? {
    employmentStatus.flatMap(EmploymentStatus.init(rawValue:))
  }

  var isJobSeeking: Bool { jobSeeking ?? false }

  /// 구직 중이면 직업 줄에 붙는 글자: 재직 + 구직 중은 "이직 중", 그 밖의 구직 중은 "구직 중"(서버 profile.md "직업 줄의 글자")
  var seekingText: String? {
    guard isJobSeeking else { return nil }
    return knownEmploymentStatus == .employed ? "이직 중" : "구직 중"
  }
}

nonisolated extension MyProfile {
  /// 직업 네 칸(지금 상태 · 현직업 · 희망 직무 · 구직 중) 가운데 값이 있는 칸이 있다. 없으면 서버가 `jobPublic`을 늘 꺼 둔다
  var hasJobValues: Bool {
    employmentStatus != nil || !currentJobs.isEmpty || !desiredJobs.isEmpty || isJobSeeking
  }
}

/// 직업을 보이는 글(서버 profile.md "표시 규칙", 세 플랫폼 공통)
nonisolated enum ProfileJobText {
  /// 조직 사슬 앞부분 글: 상위 조직이 3곳 이상이면 가운데를 줄여 `맨 위 › … › 바로 위 › `, 아니면 `상위 › 상위 › `.
  /// 상위가 없으면 `nil`. 글자 폭을 재지 않는 정해진 규칙이다
  static func chainPrefix(ancestors: [String]) -> String? {
    guard let first = ancestors.first, let last = ancestors.last else { return nil }
    let names = ancestors.count >= 3 ? [first, "…", last] : ancestors
    return names.joined(separator: " › ") + " › "
  }

  /// 현직업 한 줄의 둘째 글(`백엔드 · 대리`). 직무도 직급도 없으면 `nil`
  static func detail(of job: CurrentJob) -> String? {
    let text = [job.job?.name, job.rank?.name].compactMap { $0 }.joined(separator: " · ")
    return text.isEmpty ? nil : text
  }

  /// 프로필 머리와 프로필 수정 "직업" 줄에 보이는 한 줄: 첫 현직업 `조직 · 직무 · 직급`과 나머지 개수(` 외 1`).
  /// 첫 현직업이 학교 안의 단위(단과대학 · 학과)면 학교 이름을 앞에 붙인다(`서울대학교 컴퓨터공학부`).
  /// 직무도 직급도 없는데 학생이면 `학생`을 붙이고, 구직 중이면 끝에 `이직 중` / `구직 중`을 붙인다.
  /// 현직업이 없으면 구직 중 글자만(꺼져 있으면 지금 상태 글자만) 보인다. 보일 것이 없으면 `nil`
  static func summary(for profile: any ProfileContent) -> String? {
    let status = profile.knownEmploymentStatus
    guard let first = profile.currentJobs.first else { return profile.seekingText ?? status?.label }
    var parts = [organizationName(of: first.organization)]
    if let name = first.job?.name { parts.append(name) }
    if let name = first.rank?.name { parts.append(name) }
    if parts.count == 1, status == .student { parts.append(EmploymentStatus.student.label) }
    let others = profile.currentJobs.count - 1
    return parts.joined(separator: " · ") + (others > 0 ? " 외 \(others)" : "")
      + (profile.seekingText.map { " · \($0)" } ?? "")
  }

  private static func organizationName(of organization: Organization) -> String {
    if organization.kind == "SCHOOL", let school = organization.ancestors.first {
      return "\(school.name) \(organization.name)"
    }
    return organization.name
  }
}
