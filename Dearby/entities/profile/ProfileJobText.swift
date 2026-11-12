import Foundation

nonisolated extension EmploymentStatus {
  /// 화면 글자. 무직의 글자(구직 중 · 쉬는 중)는 서버에서 아직 정해지지 않아(dearby-server#139) "무직"을 쓰고 정해지면 여기만 고친다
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
}

nonisolated extension MyProfile {
  /// 직업 세 칸(지금 상태 · 현직업 · 희망 직무) 가운데 값이 있는 칸이 있다. 없으면 서버가 `jobPublic`을 늘 꺼 둔다
  var hasJobValues: Bool {
    employmentStatus != nil || !currentJobs.isEmpty || !desiredJobs.isEmpty
  }
}

/// 현직업 한 줄의 글(서버 profile.md "표시 규칙", 세 플랫폼 공통): `[상위 조직 › ] 조직 · 직무 · 직급`.
/// 직무나 직급이 없으면 그 부분만 뺀다. 직무도 직급도 없을 때 지금 상태가 학생이면 `OO대학교 · 학생`을 보인다
nonisolated enum ProfileJobText {
  /// 조직 사슬(최상위 → 바로 위 → 조직). 상위 조직이 3곳 이상이면 가운데를 줄여 `맨 위 › … › 바로 위 › 조직`.
  /// 글자 폭을 재지 않는 정해진 규칙이다
  static func chain(ancestors: [String], organization: String) -> String {
    let names: [String]
    if ancestors.count >= 3, let first = ancestors.first, let last = ancestors.last {
      names = [first, "…", last, organization]
    } else {
      names = ancestors + [organization]
    }
    return names.joined(separator: " › ")
  }

  static func line(for job: CurrentJob, status: EmploymentStatus?) -> String {
    var parts = [
      chain(ancestors: job.organization.ancestors.map(\.name), organization: job.organization.name)
    ]
    if let name = job.job?.name { parts.append(name) }
    if let name = job.rank?.name { parts.append(name) }
    if parts.count == 1, status == .student { parts.append(EmploymentStatus.student.label) }
    return parts.joined(separator: " · ")
  }

  /// 프로필 머리에 줄로 보이는 직업 글. 현직업이 있으면 줄 하나씩(고른 순서), 없으면 지금 상태 한 줄, 그것도 없으면 빈 목록
  static func lines(for profile: any ProfileContent) -> [String] {
    let status = profile.knownEmploymentStatus
    if !profile.currentJobs.isEmpty {
      return profile.currentJobs.map { line(for: $0, status: status) }
    }
    return status.map { [$0.label] } ?? []
  }
}
