import Foundation
import Observation

/// 내 소속(`GET /v1/affiliations/me`)과 내 동아리 등록 요청(`GET /v1/club-requests/me`). 설정 › 소속 화면이 들고 있다.
/// 지우기 · 인증 · 요청은 성공한 응답으로 목록을 바로 고친다
@Observable
final class AffiliationStore {
  enum Status: Equatable {
    case loading
    case loaded
    case failed(String)
  }

  private(set) var status: Status = .loading
  private(set) var mine = MyAffiliations(verified: [], clubs: [])
  private(set) var clubRequests: [ClubRequest] = []
  @ObservationIgnored private var generation = 0

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        mine = DebugFixtures.decode(DebugFixtures.affiliations)
        clubRequests =
          DebugFixtures.decode(DebugFixtures.clubRequests, as: ClubRequestList.self)
          .items
        status = .loaded
        return
      }
    #endif
    do {
      async let affiliations = session.send(
        APIRequest(method: .get, path: "/v1/affiliations/me"), as: MyAffiliations.self)
      async let requests = session.send(
        APIRequest(method: .get, path: "/v1/club-requests/me"), as: ClubRequestList.self)
      let (received, list) = try await (affiliations, requests)
      guard started == generation else { return }
      mine = received
      clubRequests = list.items
      status = .loaded
    } catch is CancellationError {
    } catch {
      guard started == generation else { return }
      if status != .loaded { status = .failed(LoadFailure.message(for: error, subject: "소속")) }
    }
  }

  /// 기관 이메일 인증(새로 · 다시 인증). 실패는 문장으로 던진다
  func verify(organizationID: String, idToken: String, using session: SessionStore)
    async throws(AffiliationFailure) -> Affiliation
  {
    let affiliation: Affiliation
    do {
      #if DEBUG
        if DebugFixtures.isOn {
          affiliation =
            DebugFixtures.decode(DebugFixtures.affiliations, as: MyAffiliations.self)
            .verified[0]
          upsert(affiliation)
          return affiliation
        }
      #endif
      affiliation = try await session.send(
        APIRequest(
          method: .post, path: "/v1/affiliations",
          body: AffiliationBody(organizationId: organizationID, idToken: idToken)),
        as: Affiliation.self)
    } catch {
      throw AffiliationFailure(error)
    }
    upsert(affiliation)
    return affiliation
  }

  /// 소속 지우기. 이미 없으면(404) 지운 것으로 본다
  func remove(_ affiliation: Affiliation, using session: SessionStore)
    async throws(AffiliationFailure)
  {
    #if DEBUG
      if DebugFixtures.isOn {
        mine = MyAffiliations(
          verified: mine.verified.filter { $0.id != affiliation.id }, clubs: mine.clubs)
        return
      }
    #endif
    do {
      try await session.send(
        APIRequest(method: .delete, path: "/v1/affiliations/\(affiliation.id)"))
    } catch let error as APIError where error.status == 404 {
    } catch {
      throw AffiliationFailure(error)
    }
    mine = MyAffiliations(
      verified: mine.verified.filter { $0.id != affiliation.id }, clubs: mine.clubs)
  }

  /// 동아리 등록 요청
  func requestClub(_ body: ClubRequestBody, using session: SessionStore)
    async throws(AffiliationFailure)
  {
    let request: ClubRequest
    do {
      #if DEBUG
        if DebugFixtures.isOn {
          request =
            DebugFixtures.decode(DebugFixtures.clubRequests, as: ClubRequestList.self)
            .items[0]
          clubRequests.insert(request, at: 0)
          return
        }
      #endif
      request = try await session.send(
        APIRequest(method: .post, path: "/v1/club-requests", body: body), as: ClubRequest.self)
    } catch {
      throw AffiliationFailure(error)
    }
    clubRequests.insert(request, at: 0)
  }

  private func upsert(_ affiliation: Affiliation) {
    var verified = mine.verified.filter { $0.organization.id != affiliation.organization.id }
    verified.insert(affiliation, at: 0)
    mine = MyAffiliations(verified: verified, clubs: mine.clubs)
  }
}

/// 소속 · 동아리 요청이 실패했을 때 보일 문장(서버 affiliation.md · email-verification.md의 오류)
nonisolated struct AffiliationFailure: Error, Equatable {
  let message: String
  /// 링크를 다시 받아야 한다(토큰이 틀렸거나 이미 쓰였다)
  var needsNewLink = false

  static let disabled = AffiliationFailure(message: "지금은 소속 인증을 할 수 없어요")

  init(message: String, needsNewLink: Bool = false) {
    self.message = message
    self.needsNewLink = needsNewLink
  }

  init(_ error: any Error) {
    guard let error = error as? APIError else {
      self.init(message: "잠시 뒤 다시 시도해 주세요")
      return
    }
    switch (error.status, error.code) {
    case (503, _): self = .disabled
    case (_, "ORGANIZATION_NOT_LEAF"):
      self.init(message: "학과처럼 가장 아래 단계의 조직을 골라 주세요")
    case (_, "CLUB_USES_PARTICIPATION"):
      self.init(message: "동아리는 이메일 대신 참가 기록으로 소속이 생겨요")
    case (_, "EMAIL_DOMAIN_MISMATCH"):
      self.init(message: "이 조직의 이메일 주소가 아니에요. 기관 이메일로 다시 받아 주세요", needsNewLink: true)
    case (_, "ORGANIZATION_HAS_NO_DOMAIN"):
      self.init(message: "이 조직은 아직 이메일로 인증할 수 없어요")
    case (_, "EMAIL_TOKEN_INVALID"), (_, "EMAIL_TOKEN_ALREADY_USED"):
      self.init(message: "링크가 만료됐거나 이미 쓰였어요. 인증 메일을 다시 받아 주세요", needsNewLink: true)
    case (429, _):
      self.init(message: "오늘은 인증을 더 할 수 없어요. 내일 다시 해 주세요")
    case (400, _):
      self.init(message: error.detail ?? "입력한 내용을 확인해 주세요")
    case (404, _):
      self.init(message: "찾을 수 없는 조직이에요")
    default:
      if case .transport = error {
        self.init(message: "인터넷 연결을 확인하고 다시 시도해 주세요")
      } else {
        self.init(message: "잠시 뒤 다시 시도해 주세요")
      }
    }
  }
}
