#if DEBUG
  import Foundation

  /// 팀의 가짜 응답(서버 team.md의 예시 모양). `DEARBY_FIXTURE_TEAM`:
  /// `leader`(지원 전 팀의 팀장, 초대 하나를 기다림) · `member`(팀원) · `external` · `externalMember` · `externalNone`(수집한 활동의 팀장 · 팀원 · 팀 없음, 활동은 바깥 신청) · `applied`(팀으로 지원함) · `formation`(활동 안 팀 꾸리기 기간, 팀 없음) ·
  /// 주지 않으면 팀을 받는 활동이고 팀이 없다. 팀원 하린은 연락처와 받은 명함이 있고 민지는 둘 다 없다(명함 주고받기를 권한다). `DEARBY_FIXTURE_TEAMINVITE=1`이면 받은 초대가 하나 있다
  extension DebugFixtures {
    private static var teamMode: String? { value("TEAM") }

    /// 팀 기록 결과: 팀장 자신의 지원함 기록과, 민지를 건너뛴 모습
    static func teamRecordResult(activityID: String) -> TeamRecordOutcome {
      guard let json = myActivity(activityID: activityID, approval: "SELF", trackIDs: []) else {
        return .failed("가짜 내 활동이 없어요")
      }
      return .recorded(
        TeamRecordResult(
          myActivity: decode(json, as: MyActivity.self), appliedUserIds: [userID, "u-harin"],
          skippedUserIds: ["u-minji"]))
    }

    static var teamSettings: String {
      let formation = teamMode == "formation"
      if teamMode?.hasPrefix("external") == true {
        return
          #"{"applyMode": "INDIVIDUAL", "minMembers": null, "maxMembers": null, "inActivity": false, "formationPeriod": null, "formationOpen": false}"#
      }
      return """
        {"applyMode": "\(formation ? "INDIVIDUAL" : "EITHER")", "minMembers": 2, "maxMembers": 4, "inActivity": \(formation),
         "formationPeriod": {"from": {"date": "2026-11-10", "time": null}, "to": {"date": "2026-11-30", "time": null}},
         "formationOpen": \(formation)}
        """
    }

    private static let members = """
      [{"userId": "\(userID)", "handle": "doyun", "name": "도윤", "imageUrl": null, "leader": LEADER_ME, "joinedAt": "2026-11-16T18:36:39Z"},
       {"userId": "u-harin", "handle": "harin", "name": "하린", "imageUrl": null, "leader": LEADER_OTHER, "joinedAt": "2026-11-16T19:00:00Z",
        "contacts": [{"type": "email", "value": "harin@example.com", "externalId": null, "verified": true},
                     {"type": "phone", "value": "01012345678", "externalId": null, "verified": false},
                     {"type": "discord", "value": "harin", "externalId": "123456789012345678", "verified": null}],
        "receivedCardId": "3d06a2bf-7862-4ed9-9901-0162a95e4559"},
       {"userId": "u-minji", "handle": "minji", "name": "민지", "imageUrl": null, "leader": false, "joinedAt": "2026-11-16T20:00:00Z",
        "contacts": [], "receivedCardId": null}]
      """

    static var myTeam: String? {
      guard let mode = teamMode, mode != "formation", mode != "externalNone" else { return nil }
      let leader = mode != "member" && mode != "externalMember"
      let external = mode.hasPrefix("external")
      let list = members.replacingOccurrences(of: "LEADER_ME", with: "\(leader)")
        .replacingOccurrences(of: "LEADER_OTHER", with: "\(!leader)")
      let invitations =
        mode == "leader"
        ? """
        [{"id": "inv-1", "kind": "INVITE", "status": "PENDING",
          "team": {"id": "team-1", "activityId": "ac000000-0000-4000-8000-000000000001", "name": "알파", "origin": "PRE_APPLY"},
          "user": {"userId": "u-seojun", "handle": "seojun", "name": "서준", "imageUrl": null},
          "sender": {"userId": "\(userID)", "handle": "doyun", "name": "도윤", "imageUrl": null},
          "message": "같이 해요", "reply": null, "createdAt": "2026-11-17T01:00:00Z", "answeredAt": null}]
        """ : "[]"
      return """
        {"id": "team-1", "activityId": "ac000000-0000-4000-8000-000000000001", "name": "알파",
         "intro": "온디바이스 AI로 접근성 앱을 만들어요.", "origin": "PRE_APPLY",
         "status": "\(mode == "applied" ? "APPLIED" : "FORMING")",
         "leaderId": "\(leader ? userID : "u-harin")", "members": \(list), "invitations": \(invitations),
         "minMembers": \(external ? "null" : "2"), "maxMembers": \(external ? "null" : "4"), "editable": true,
         "selfRecorded": \(external), "appliedAt": null, "createdAt": "2026-11-16T18:36:39Z"}
        """
    }

    static var teamInbox: String {
      guard value("TEAMINVITE") == "1" else { return #"{"received": [], "sent": []}"# }
      return """
        {"received": [{"id": "inv-2", "kind": "INVITE", "status": "PENDING",
          "team": {"id": "team-2", "activityId": "ac000000-0000-4000-8000-000000000001", "name": "베타", "origin": "PRE_APPLY"},
          "user": {"userId": "\(userID)", "handle": "doyun", "name": "도윤", "imageUrl": null},
          "sender": {"userId": "u-jiho", "handle": "jiho", "name": "지호", "imageUrl": null},
          "message": "지난번 밋업에서 이야기한 아이디어로 같이 나가요!", "reply": null,
          "createdAt": "2026-11-17T02:00:00Z", "answeredAt": null}], "sent": []}
        """
    }

    static let teamCandidates = """
      {"items": [
        {"userId": "u-seojun", "handle": "seojun", "name": "서준", "imageUrl": null, "bio": "백엔드를 좋아하는 학생이에요", "teamId": null, "teamName": null, "optedOut": null},
        {"userId": "u-yuna", "handle": "yuna.k", "name": "유나", "imageUrl": null, "bio": null, "teamId": "team-3", "teamName": "감마", "optedOut": null}],
       "totalCount": 2}
      """

    static let teamList = """
      {"items": [{"id": "team-3", "activityId": "ac000000-0000-4000-8000-000000000001", "name": "감마", "intro": "디자인과 개발을 함께 해요",
        "origin": "IN_ACTIVITY", "status": "ACTIVE", "leaderId": "u-yuna",
        "members": [{"userId": "u-yuna", "handle": "yuna.k", "name": "유나", "imageUrl": null, "leader": true, "joinedAt": "2026-11-16T18:36:39Z"}],
        "invitations": [], "minMembers": 2, "maxMembers": 4, "editable": true, "appliedAt": null, "createdAt": "2026-11-16T18:36:39Z"}],
       "totalCount": 1}
      """
  }
#endif
