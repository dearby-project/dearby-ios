import Foundation

// 프로필의 직업 세 칸: 지금 상태 · 현직업 · 희망 직무(서버 profile.md "직업"). 셋은 `jobPublic` 하나로 함께 공개한다.
// 분류 이름은 요청의 `Accept-Language`로 고른 글 하나다(URLSession이 기기 언어로 자동으로 붙인다)

/// 지금 상태. 응답은 문자열로 받아(`MyProfile.employmentStatus`) 앱이 모르는 값이 와도 프로필 전체를 읽을 수 있게 하고,
/// 보내는 쪽(`ProfilePatch`)만 이 종류를 쓴다
nonisolated enum EmploymentStatus: String, Codable, CaseIterable, Sendable {
  case employed = "EMPLOYED"
  case student = "STUDENT"
  case unemployed = "UNEMPLOYED"
  case freelance = "FREELANCE"
}

/// 현직업 한 줄(응답). 직무와 직급은 비어 있을 수 있다(학생처럼 직무가 없을 때). 같은 조직 · 직무는 두 번 들어가지 못해
/// 조직 id와 직무 id가 줄을 가른다
nonisolated struct CurrentJob: Decodable, Hashable, Identifiable, Sendable {
  let organization: Organization
  let job: ClassificationRef?
  let rank: ClassificationRef?

  var id: String { "\(organization.id)/\(job?.id ?? "")" }
}

/// 현직업 한 줄(요청). 조직은 목록에서 고른 `organizationId`와 목록에 없어 이름으로 더하는 `organizationName` 가운데 하나만 보낸다.
/// 값이 `nil`인 칸은 보내지 않는다. `currentJobs`는 통째로 바뀌므로 `rankId`를 빼면 그 현직업의 직급이 지워진다
nonisolated struct CurrentJobInput: Encodable, Equatable, Sendable {
  var organizationId: String?
  var organizationName: String?
  var jobId: String?
  var rankId: String?
}

nonisolated extension CurrentJob {
  /// 지금 값을 그대로 다시 보내는 요청 줄(다른 줄을 바꾸는 저장에서 이 줄을 지켜 두는 데 쓴다)
  var input: CurrentJobInput {
    CurrentJobInput(organizationId: organization.id, jobId: job?.id, rankId: rank?.id)
  }
}
