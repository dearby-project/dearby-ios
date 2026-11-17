#if DEBUG
  import Foundation

  /// 앱 참여 신청의 가짜 응답(서버 participation.md "지원서 질문과 답변"의 예시 모양).
  /// `DEARBY_FIXTURE_JOIN=approval|instant`: 가짜 활동 첫 줄(개발 부트캠프 14기)을 앱 참여 활동으로 바꾼다.
  /// `DEARBY_FIXTURE_APPLICATION=pending|approved|rejected`: 그 활동에 낸 신청. `DEARBY_FIXTURE_TRACKFULL=t-seoul`: 정원이 찬 트랙(쉼표로 여럿)
  extension DebugFixtures {
    static let applicationQuestions = """
      {"questions": [
        {"id": "q-name", "kind": "SHORT_TEXT", "title": "실명", "description": null, "required": true, "options": []},
        {"id": "q-why", "kind": "LONG_TEXT", "title": "지원 동기", "description": "이 과정에서 무엇을 하고 싶은지 적어 주세요.", "required": false, "options": []},
        {"id": "q-level", "kind": "SINGLE_CHOICE", "title": "개발 경험", "description": null, "required": true, "options": ["처음이에요", "1년 미만", "1년 이상"]},
        {"id": "q-like", "kind": "MULTIPLE_CHOICE", "title": "관심 분야", "description": null, "required": false, "options": ["앱", "백엔드", "AI"]},
        {"id": "q-link", "kind": "LINK", "title": "포트폴리오", "description": null, "required": false, "options": []}],
       "locked": true}
      """

    static var applicationState: String? { value("APPLICATION") }

    static var fullTrackIDs: Set<String> {
      Set((value("TRACKFULL") ?? "").split(separator: ",").map(String.init))
    }

    /// 서버의 409 `TRACK_FULL` 본문(트랙 id와 이름이 실린다)
    static func trackFullError(_ trackID: String) -> APIError {
      let names = ["t-seoul": "서울", "t-daejeon": "대전", "t-ai": "AI 과정", "t-web": "웹 과정"]
      return .http(
        status: 409,
        problem: ProblemDetail(
          type: nil, title: "Conflict", status: 409, detail: "트랙 정원이 찼어요: \(trackID)",
          instance: nil, code: "TRACK_FULL", trackId: trackID, trackName: names[trackID]))
    }

    static func myApplication(activityID: String) -> String? {
      guard let state = applicationState else { return nil }
      return """
        {"activityId": "\(activityID)", "approvalStatus": "\(state.uppercased())", "appliedAt": "2026-11-16T15:42:36.896Z",
         "decidedAt": null, "trackIds": ["t-seoul", "t-ai"],
         "answers": [{"questionId": "q-name", "kind": "SHORT_TEXT", "title": "실명", "text": "김도윤", "choices": []},
                     {"questionId": "q-level", "kind": "SINGLE_CHOICE", "title": "개발 경험", "text": null, "choices": ["1년 이상"]},
                     {"questionId": "q-like", "kind": "MULTIPLE_CHOICE", "title": "관심 분야", "text": null, "choices": ["앱", "AI"]}]}
        """
    }

    /// 신청한 뒤의 내 기록(가짜 신청이 돌려준다). 승인 방식이면 대기, 바로 참여면 승인
    static func appliedActivity(activityID: String, trackIDs: [String]) -> MyActivity? {
      let approval = value("JOIN") == "instant" ? "APPROVED" : "PENDING"
      return myActivity(activityID: activityID, approval: approval, trackIDs: trackIDs).map {
        decode($0, as: MyActivity.self)
      }
    }
  }
#endif
