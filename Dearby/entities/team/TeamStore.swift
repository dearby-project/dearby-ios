import Foundation
import Observation

/// 한 활동의 팀(서버 team.md): 팀 설정 · 내 팀 · 이 활동의 초대함 · 활동 안 팀 꾸리기(팀 찾기 · 초대 받지 않기).
/// 활동 상세의 `팀` 묶음과 팀 화면이 함께 쓴다(활동 상세가 하나 만든다). 바꾸는 요청은 실패하면 문구를 돌려주고, 되면 내 팀을 다시 받는다
@Observable
final class TeamStore {
  let activityID: String
  private(set) var settings: TeamSettings?
  /// 그 활동에서 내가 든 팀. 없으면 nil
  private(set) var myTeam: Team?
  /// 이 활동의 나에게 온 초대(내가 팀장이면 내 팀에 온 합류 요청도)
  private(set) var received: [TeamInvitation] = []
  /// 활동 안 팀 꾸리기: 팀 찾기 목록 · 팀 목록 · 초대 받지 않기
  private(set) var candidates: [TeamCandidate] = []
  private(set) var teams: [Team] = []
  private(set) var optedOut: Bool?
  private(set) var isWorking = false

  init(activityID: String) {
    self.activityID = activityID
  }

  /// 팀 묶음을 둘지: 팀을 받거나 활동 안에서 꾸리는 활동, 또는 내가 이미 팀에 들었다
  var isVisible: Bool { (settings?.usesTeams ?? false) || myTeam != nil || !received.isEmpty }

  func isLeader(_ session: SessionStore) -> Bool {
    guard let myTeam, let userID = session.userID else { return false }
    return myTeam.leaderId == userID
  }

  // MARK: 불러오기

  /// 설정(토큰 없이)과, 로그인했으면 내 팀 · 초대함 · (기간이면) 초대 받지 않기
  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        loadFixture()
        return
      }
    #endif
    if let settings: TeamSettings = try? await session.sendPublic(
      APIRequest(method: .get, path: "/v1/activities/\(activityID)/team-settings"))
    {
      self.settings = settings
    }
    guard session.userID != nil else {
      myTeam = nil
      received = []
      return
    }
    await loadMine(using: session)
    if settings?.formationOpen == true {
      let state: TeamOptOut? = try? await session.send(
        APIRequest(method: .get, path: "/v1/team-opt-outs/\(activityID)"))
      optedOut = state?.optedOut
    }
  }

  /// 내 팀과 초대함만 다시 받는다
  func loadMine(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    do {
      myTeam = try await session.send(
        APIRequest(method: .get, path: "/v1/my-teams/\(activityID)"))
    } catch let error as APIError where error.status == 404 {
      myTeam = nil
    } catch {}
    if let inbox: TeamInvitationInbox = try? await session.send(
      APIRequest(method: .get, path: "/v1/team-invitations/me"))
    {
      received = inbox.received.filter { $0.team.activityId == activityID }
    }
  }

  /// 활동 안 팀 꾸리기의 팀 찾기 목록과 팀 목록
  func loadFormation(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn {
        candidates =
          DebugFixtures.decode(DebugFixtures.teamCandidates, as: TeamCandidateList.self).items
        teams = DebugFixtures.decode(DebugFixtures.teamList, as: TeamList.self).items
        return
      }
    #endif
    async let people: TeamCandidateList? = try? session.send(
      APIRequest(method: .get, path: "/v1/activities/\(activityID)/team-candidates"))
    async let list: TeamList? = try? session.send(
      APIRequest(method: .get, path: "/v1/activities/\(activityID)/teams"))
    if let people = await people { candidates = people.items }
    if let list = await list { teams = list.items }
  }

  // MARK: 팀

  func create(name: String, intro: String, using session: SessionStore) async -> String? {
    await change(using: session) {
      let team: Team = try await session.send(
        APIRequest(
          method: .post, path: "/v1/activities/\(self.activityID)/teams",
          body: TeamBody(name: name, intro: intro.isEmpty ? nil : intro)))
      self.myTeam = team
    }
  }

  func update(name: String, intro: String, using session: SessionStore) async -> String? {
    guard let team = myTeam else { return nil }
    return await change(using: session) {
      self.myTeam = try await session.send(
        APIRequest(
          method: .put, path: "/v1/teams/\(team.id)",
          body: TeamBody(name: name, intro: intro.isEmpty ? nil : intro)))
    }
  }

  func disband(using session: SessionStore) async -> String? {
    guard let team = myTeam else { return nil }
    return await change(using: session) {
      try await session.send(APIRequest(method: .delete, path: "/v1/teams/\(team.id)"))
      self.myTeam = nil
    }
  }

  func makeLeader(_ member: TeamMember, using session: SessionStore) async -> String? {
    guard let team = myTeam else { return nil }
    return await change(using: session) {
      self.myTeam = try await session.send(
        APIRequest(
          method: .put, path: "/v1/teams/\(team.id)/leader",
          body: TeamLeaderBody(userId: member.userId)))
    }
  }

  /// 내보내기(팀장) · 나가기(본인, 팀장이면 `successor`에게 넘기며)
  func remove(_ userID: String, successor: String? = nil, using session: SessionStore) async
    -> String?
  {
    guard let team = myTeam else { return nil }
    let leaving = userID == session.userID
    return await change(using: session) {
      try await session.send(
        APIRequest(
          method: .delete, path: "/v1/teams/\(team.id)/members/\(userID)",
          query: successor.map { [URLQueryItem(name: "successor", value: $0)] } ?? []))
      if leaving { self.myTeam = nil } else { await self.loadMine(using: session) }
    }
  }

  // MARK: 초대

  func invite(handle: String?, userID: String?, message: String, using session: SessionStore)
    async -> String?
  {
    guard let team = myTeam else { return nil }
    return await change(using: session) {
      let _: TeamInvitation = try await session.send(
        APIRequest(
          method: .post, path: "/v1/teams/\(team.id)/invitations",
          body: TeamInviteBody(
            handle: userID == nil ? handle : nil, userId: userID,
            message: message.isEmpty ? nil : message)))
      await self.loadMine(using: session)
    }
  }

  func cancel(_ invitation: TeamInvitation, using session: SessionStore) async -> String? {
    await change(using: session) {
      try await session.send(
        APIRequest(method: .delete, path: "/v1/team-invitations/\(invitation.id)"))
      await self.loadMine(using: session)
    }
  }

  /// 받은 초대(또는 내 팀에 온 합류 요청)에 답한다
  func answer(
    _ invitation: TeamInvitation, accept: Bool, reply: String, using session: SessionStore
  ) async -> String? {
    await change(using: session) {
      let _: TeamInvitation = try await session.send(
        APIRequest(
          method: .put, path: "/v1/team-invitations/\(invitation.id)",
          body: TeamAnswerBody(
            status: accept ? "ACCEPTED" : "DECLINED", reply: reply.isEmpty ? nil : reply)))
      self.received.removeAll { $0.id == invitation.id }
      await self.loadMine(using: session)
    }
  }

  func requestJoin(_ team: Team, message: String, using session: SessionStore) async -> String? {
    await change(using: session) {
      let _: TeamInvitation = try await session.send(
        APIRequest(
          method: .post, path: "/v1/teams/\(team.id)/join-requests",
          body: TeamMessageBody(message: message.isEmpty ? nil : message)))
    }
  }

  func setOptedOut(_ on: Bool, using session: SessionStore) async -> String? {
    await change(using: session) {
      let state: TeamOptOut = try await session.send(
        APIRequest(method: on ? .put : .delete, path: "/v1/team-opt-outs/\(self.activityID)"))
      self.optedOut = state.optedOut
    }
  }

  // MARK: 팀으로 지원

  /// 팀으로 지원(팀장). 다시 부르면 구분 · 답 바꾸기다
  func apply(trackIDs: [String], answers: [AnswerBody]?, using session: SessionStore) async
    -> String?
  {
    guard let team = myTeam else { return nil }
    return await change(using: session) {
      self.myTeam = try await session.send(
        APIRequest(
          method: .post, path: "/v1/teams/\(team.id)/application",
          body: ApplicationBody(trackIds: trackIDs, answers: answers)))
    }
  }

  func cancelApplication(using session: SessionStore) async -> String? {
    guard let team = myTeam else { return nil }
    return await change(using: session) {
      self.myTeam = try await session.send(
        APIRequest(method: .delete, path: "/v1/teams/\(team.id)/application"))
    }
  }

  // MARK: 수집한 활동의 팀 기록

  /// 팀의 지원함(팀장): 팀장과 지금 팀원 모두의 기록을 지원함과 그 구분으로 담는다
  func recordApplied(trackIDs: [String], using session: SessionStore) async -> TeamRecordOutcome {
    guard let team = myTeam else { return .failed("팀을 찾을 수 없어요") }
    return await record(using: session) {
      try await session.send(
        APIRequest(
          method: .put, path: "/v1/teams/\(team.id)/record",
          body: TeamRecordBody(trackIds: trackIDs.isEmpty ? nil : trackIDs)))
    }
  }

  /// 팀의 단계 결과(팀장): 선택지를 남기거나(nil이면 지워 대기로 되돌린다) 팀원 모두에게 같게 남긴다
  func recordStage(scheduleID: String, optionID: String?, using session: SessionStore) async
    -> TeamRecordOutcome
  {
    guard let team = myTeam else { return .failed("팀을 찾을 수 없어요") }
    return await record(using: session) {
      if let optionID {
        return try await session.send(
          APIRequest(
            method: .put, path: "/v1/teams/\(team.id)/stage-records",
            body: TeamStageRecordBody(scheduleId: scheduleID, statusOptionId: optionID)))
      }
      return try await session.send(
        APIRequest(
          method: .delete, path: "/v1/teams/\(team.id)/stage-records",
          query: [URLQueryItem(name: "scheduleId", value: scheduleID)]))
    }
  }

  /// 건너뛴 팀원의 이름(지금 팀원 목록에서 찾는다)
  func names(of userIDs: [String]) -> [String] {
    userIDs.compactMap { id in myTeam?.members.first { $0.userId == id }?.displayName }
  }

  private func record(
    using session: SessionStore, _ work: () async throws -> TeamRecordResult
  ) async -> TeamRecordOutcome {
    guard !isWorking else { return .busy }
    isWorking = true
    defer { isWorking = false }
    #if DEBUG
      if DebugFixtures.isOn { return DebugFixtures.teamRecordResult(activityID: activityID) }
    #endif
    do {
      return .recorded(try await work())
    } catch SessionError.signedOut {
      return .busy
    } catch is CancellationError {
      return .busy
    } catch {
      return .failed(TeamText.failure(error))
    }
  }

  /// 바꾸는 요청 하나. 실패하면 문구
  private func change(using session: SessionStore, _ work: () async throws -> Void) async
    -> String?
  {
    guard !isWorking else { return nil }
    isWorking = true
    defer { isWorking = false }
    #if DEBUG
      if DebugFixtures.isOn { return nil }
    #endif
    do {
      try await work()
      return nil
    } catch SessionError.signedOut {
      return nil
    } catch is CancellationError {
      return nil
    } catch {
      return TeamText.failure(error)
    }
  }

  #if DEBUG
    private func loadFixture() {
      settings = DebugFixtures.decode(DebugFixtures.teamSettings, as: TeamSettings.self)
      myTeam = DebugFixtures.myTeam.map { DebugFixtures.decode($0, as: Team.self) }
      received =
        DebugFixtures.decode(DebugFixtures.teamInbox, as: TeamInvitationInbox.self).received
      optedOut = settings?.formationOpen == true ? false : nil
    }
  #endif
}

/// 팀 기록 요청의 결과
enum TeamRecordOutcome {
  case recorded(TeamRecordResult)
  case failed(String)
  /// 다른 요청이 도는 중이거나 로그아웃 · 취소로 아무것도 하지 않았다
  case busy
}

/// 팀 요청이 실패했을 때의 글(서버 team.md, 웹 entities/team/lib/messages.ts와 같은 글)
nonisolated enum TeamText {
  static func failure(_ error: Error) -> String {
    switch error {
    case APIError.transport: return "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError:
      switch error.code {
      case "TEAMS_NOT_ACCEPTED": return "이 활동은 팀으로 지원받지 않아요"
      case "TEAM_LOCKED": return "모집이 끝나 팀을 고칠 수 없어요"
      case "ALREADY_IN_TEAM": return "이미 이 활동의 다른 팀에 들어 있어요"
      case "ALREADY_APPLIED": return "이미 이 활동에 개인으로 지원했어요"
      case "NOT_CONNECTED": return "서로 명함을 주고받았거나 참가자 목록에서 서로 보이는 사람만 초대할 수 있어요"
      case "USER_BLOCKED": return "차단한 사람은 초대할 수 없어요. 설정 › 차단한 사람에서 풀 수 있어요"
      case "TEAM_FULL": return "팀이 최대 인원이에요"
      case "ALREADY_INVITED": return "이미 초대해 답을 기다리고 있어요"
      case "TOO_MANY_INVITATIONS": return "답을 기다리는 초대가 10건이에요. 답을 받거나 거둔 뒤에 보내 주세요"
      case "INVITATION_CLOSED": return "이미 답했거나 거둔 초대예요"
      case "INVITATION_NOT_FOUND": return "초대를 찾을 수 없어요"
      case "LEADER_MUST_TRANSFER": return "팀장을 다른 팀원에게 넘긴 뒤에 나갈 수 있어요"
      case "TEAM_APPLIED": return "지원한 팀은 지원을 취소한 뒤에 해체할 수 있어요"
      case "NOT_TEAM_LEADER": return "팀장만 할 수 있어요"
      case "TEAM_SIZE_OUT_OF_RANGE": return "팀원 수가 지원할 수 있는 인원 범위 밖이에요"
      case "MEMBER_ALREADY_APPLIED": return "이미 이 활동에 지원한 팀원이 있어요"
      case "RECRUITMENT_NOT_OPEN": return "모집 중이 아니에요"
      case "ACTIVITY_STARTED": return "활동이 시작돼 팀 지원을 취소할 수 없어요"
      case "FULL": return "정원이 찼어요"
      case "TRACK_FULL": return ApplicationText.trackFull(error)
      case "TRACK_CHANGE_CLOSED": return ApplicationText.trackChangeClosed
      case "NOT_PARTICIPANT": return "참여가 확정된 사람만 할 수 있어요"
      case "CANNOT_INVITE": return "이 사람은 지금 초대를 받지 않아요"
      case "CANNOT_REQUEST": return "이 팀에는 합류를 요청할 수 없어요"
      case "NO_TEAM_LEADER": return "팀장이 없는 팀이에요. 호스트에게 요청해 주세요"
      case "TEAM_MEMBER_NOT_FOUND": return "그 사이 팀을 나간 사람이에요"
      case "TEAM_ONLY": return "이 활동은 팀으로만 지원받아요"
      case "IN_TEAM": return "팀에 든 사람은 팀으로 지원해요. 팀장이 지원하면 함께 신청돼요"
      case "TEAM_APPLICATION": return "팀으로 낸 신청은 팀장이 바꿔요"
      case "ALREADY_REQUESTED": return "이미 합류를 요청해 답을 기다리고 있어요"
      case "APPLICATION_DECIDED": return "확정된 팀의 지원서는 고칠 수 없어요"
      case "ANSWER_REQUIRED": return "꼭 답해야 하는 질문이 있어요"
      case "PROFILE_NOT_FOUND": return "그 핸들의 프로필이 없어요"
      case "NOT_APP_JOIN": return "바깥 사이트에서 지원하는 활동이에요. 팀장이 팀의 기록을 남겨요"
      case "APP_JOIN_ACTIVITY": return "앱으로 지원하는 활동의 팀은 팀 기록을 남기지 않아요"
      case "NOT_APPLIED", "MY_ACTIVITY_NOT_FOUND": return "지원함을 먼저 남겨 주세요"
      case "STAGE_NOT_IN_MY_SCHEDULES": return "팀장이 고른 트랙에 없는 단계예요"
      case "TEAM_NOT_FOUND": return "팀을 찾을 수 없어요"
      default:
        if error.status == 400 { return error.detail ?? "입력한 내용을 확인해 주세요" }
        if error.status == 429 { return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요" }
        return "하지 못했어요. 다시 시도해 주세요"
      }
    default: return "하지 못했어요. 다시 시도해 주세요"
    }
  }
}
