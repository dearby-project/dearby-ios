import Foundation

// 현직업을 고치는 저장 본문 만들기. 서버는 `currentJobs`를 배열째 바꾸므로 한 줄을 바꿀 때도 나머지 줄을 지금 값 그대로 다시 보낸다
// (`rankId`를 빼면 그 줄의 직급이 지워진다). 줄은 보내는 순간의 최신 프로필에서 (조직, 직무) 키로 다시 찾는다.

/// 시트에서 편집 중인 현직업 한 줄
nonisolated struct CurrentJobDraft: Equatable, Sendable {
  enum Organization: Equatable, Sendable {
    /// 목록에서 고른 조직(미확인 조직 포함). `ancestors`는 최상위부터 바로 위 상위 조직까지의 이름이다
    case listed(id: String, name: String, ancestors: [String])
    /// 목록에 없어 이름으로 새로 더하는 조직(id 없음, 서버가 미확인 조직으로 만든다)
    case named(String)

    var name: String {
      switch self {
      case .listed(_, let name, _): name
      case .named(let name): name
      }
    }

    /// 상위 사슬을 포함한 글. 새로 더하는 조직은 사슬이 없다
    var chainText: String {
      switch self {
      case .listed(_, let name, let ancestors):
        ProfileJobText.chain(ancestors: ancestors, organization: name)
      case .named(let name): name
      }
    }

    /// 같은 조직인가: 목록의 조직은 id로, 새로 더하는 조직은 이름으로 가른다(사슬 글자는 같은 조직도 출처에 따라 다를 수 있다)
    func isSame(as other: Organization) -> Bool {
      switch (self, other) {
      case (.listed(let id, _, _), .listed(let otherID, _, _)): id == otherID
      case (.named(let name), .named(let otherName)): name == otherName
      default: false
      }
    }
  }

  var organization: Organization?
  var job: ClassificationRef?
  var rank: ClassificationRef?

  init(
    organization: Organization? = nil, job: ClassificationRef? = nil, rank: ClassificationRef? = nil
  ) {
    self.organization = organization
    self.job = job
    self.rank = rank
  }

  /// 저장된 줄을 고치기 위해 연다. 기존 줄은 미확인 조직이어도 늘 id로 가리킨다
  init(_ job: CurrentJob) {
    organization = .listed(
      id: job.organization.id, name: job.organization.name,
      ancestors: job.organization.ancestors.map(\.name))
    self.job = job.job
    rank = job.rank
  }

  /// 조직을 바꾼다. 직급은 조직 맥락에 붙으므로 다른 조직이면 비우고 직무는 둔다
  mutating func setOrganization(_ next: Organization) {
    if !(organization?.isSame(as: next) ?? false) { rank = nil }
    organization = next
  }

  /// 보낼 줄. 조직이 없으면 `nil`
  var input: CurrentJobInput? {
    switch organization {
    case .listed(let id, _, _):
      CurrentJobInput(organizationId: id, jobId: job?.id, rankId: rank?.id)
    case .named(let name):
      CurrentJobInput(organizationName: name, jobId: job?.id, rankId: rank?.id)
    case nil:
      nil
    }
  }
}

nonisolated extension ProfileEditing {
  /// 현직업 한 줄을 더하거나(`key`가 `nil`) 바꾸는 본문. 바꿀 줄(`key` = `CurrentJob.id`)이 최신 프로필에 이미 없으면 `nil` = 보낼 것이 없다.
  /// 서버가 같은 조직 · 직무를 두 번 넣는 것과 6개째를 400으로 막으므로 여기서 미리 가리지 않는다
  static func settingCurrentJob(
    _ draft: CurrentJobDraft, replacing key: String?, in profile: MyProfile
  ) -> ProfilePatch? {
    guard let input = draft.input else { return nil }
    var jobs = profile.currentJobs.map(\.input)
    if let key {
      guard let index = profile.currentJobs.firstIndex(where: { $0.id == key }) else { return nil }
      jobs[index] = input
    } else {
      jobs.append(input)
    }
    return ProfilePatch(currentJobs: jobs)
  }

  /// 현직업 한 줄을 뺀 본문. 그 줄이 이미 없으면 `nil`
  static func removingCurrentJob(_ key: String, from profile: MyProfile) -> ProfilePatch? {
    guard profile.currentJobs.contains(where: { $0.id == key }) else { return nil }
    return ProfilePatch(currentJobs: profile.currentJobs.filter { $0.id != key }.map(\.input))
  }
}
