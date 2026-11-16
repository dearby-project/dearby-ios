import Foundation

/// 조직에 등록된 프로그램(계약 02 "활동 등록" · "조직 페이지", 서버 affiliation.md "활동 등록"):
/// `GET /v1/organizations/{id}/registered-programs`(토큰 없이). 그 조직과 모든 하위 조직의 소속 회원이 연 공개 프로그램을 등록 순으로 준다.
/// 그 기관이 공식으로 주최한 것이 아니라서 조직이 연 프로그램 목록(`/programs`)과 섞지 않는다
nonisolated struct RegisteredProgramPage: Decodable, Sendable {
  let items: [Program]
  let totalCount: Int
}

enum RegisteredPrograms {
  /// 받지 못하면 nil(묶음을 그리지 않는다)
  static func load(organizationID: String, using session: SessionStore) async -> [Program]? {
    #if DEBUG
      if DebugFixtures.isOn { return DebugFixtures.registeredPrograms }
    #endif
    let request = APIRequest(
      method: .get, path: "/v1/organizations/\(organizationID)/registered-programs")
    return try? await session.sendPublic(request, as: RegisteredProgramPage.self).items
  }
}
