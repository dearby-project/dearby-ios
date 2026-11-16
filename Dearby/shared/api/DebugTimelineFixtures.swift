#if DEBUG
  /// 활동 타임라인의 가짜 응답(서버 participation.md "활동의 타임라인"의 예시 모양).
  /// `DEARBY_FIXTURE_TIMELINE`: `visitor`(방문자) · `selecting`(선발 중인 지원자) · `failed`(탈락) · `confirmed`(확정) ·
  /// `hidden`(트랙을 고르기 전). 주지 않으면 타임라인이 없는 서버처럼 지금의 일정 묶음이 보인다
  extension DebugFixtures {
    static func timeline(_ variant: String, trackIds: [String]?) -> String? {
      let picked = trackIds ?? []
      switch variant {
      case "visitor":
        return timelineJSON(statuses: nil, mine: false, trackIds: ["t-seoul", "t-ai"])
      case "selecting":
        return timelineJSON(statuses: ["PASSED", "CURRENT", "UPCOMING"], mine: true)
      case "failed":
        return timelineJSON(statuses: ["PASSED", "FAILED", "UPCOMING"], mine: true)
      case "confirmed":
        return timelineJSON(statuses: ["PASSED", "PASSED", "PASSED"], mine: true)
      case "hidden":
        // 고르면(트랙을 넘기면) 방문자 모습으로 받는다
        return picked.count == 2
          ? timelineJSON(statuses: nil, mine: false, trackIds: picked)
          : hiddenTimeline
      default:
        return nil
      }
    }

    /// 활동 한 건의 구분(타임라인과 같은 id): 서울 정원 30명 · AI 과정 정원 20명 · 웹 과정 정원 10명(찼음), 두 구분 모두 다른 트랙의 일정 가리기.
    /// `DEARBY_FIXTURE_TRACKS=capacity`면 가짜 활동 첫 줄(개발 부트캠프 14기)의 상세에 넣는다
    static var detailTrackGroups: String? {
      guard value("TRACKS") == "capacity" else { return nil }
      return """
        [{"id": "g-campus", "label": "REGION", "name": "캠퍼스", "icon": null, "hideOtherTracks": true,
          "tracks": [{"id": "t-seoul", "name": "서울", "overrides": {}, "capacity": 30},
                     {"id": "t-daejeon", "name": "대전", "overrides": {}, "capacity": null}]},
         {"id": "g-course", "label": "TRACK", "name": "과정", "icon": null, "hideOtherTracks": true,
          "tracks": [{"id": "t-ai", "name": "AI 과정", "overrides": {}, "capacity": 20},
                     {"id": "t-web", "name": "웹 과정", "overrides": {}, "capacity": 10, "full": true}]}]
        """
    }

    private static let trackGroups = """
      [{"id": "g-campus", "label": "REGION", "name": "캠퍼스", "icon": null,
        "tracks": [{"id": "t-seoul", "name": "서울"}, {"id": "t-daejeon", "name": "대전"}]},
       {"id": "g-course", "label": "TRACK", "name": "과정", "icon": null,
        "tracks": [{"id": "t-ai", "name": "AI 과정"}, {"id": "t-web", "name": "웹 과정"}]}]
      """

    private static func timelineJSON(
      statuses: [String]?, mine: Bool, trackIds: [String] = ["t-seoul", "t-ai"]
    ) -> String {
      func status(_ index: Int) -> String { statuses.map { "\"\($0[index])\"" } ?? "null" }
      let failed = statuses?.contains("FAILED") ?? false
      let applicant = statuses != nil
      let current = applicant && !failed && statuses?.contains("CURRENT") == true
      let ids = trackIds.map { "\"\($0)\"" }.joined(separator: ", ")
      return """
        {"activityId": "ac000000-0000-4000-8000-000000000001",
         "trackChoice": {"required": true, "groups": \(trackGroups), "trackIds": [\(ids)],
           "myTrackIds": \(mine ? "[\(ids)]" : "null"), "mine": \(mine)},
         "datesHidden": false,
         "selection": {"stages": [
           {"id": "s-doc", "name": "서류", "steps": [],
            "announcement": {"scheduleId": "s-doc", "title": "서류", "from": {"date": "2026-11-07", "time": null}, "to": null, "dateLabel": null},
            "status": \(status(0))},
           {"id": "s-code", "name": "코딩테스트",
            "steps": [{"scheduleId": "s-code-1", "title": "코딩테스트", "from": {"date": "2026-11-15", "time": "14:00"}, "to": {"date": "2026-11-15", "time": "16:00"}, "dateLabel": null}],
            "announcement": {"scheduleId": "s-code", "title": "코딩테스트 발표", "from": {"date": "2026-11-19", "time": null}, "to": null, "dateLabel": null},
            "status": \(status(1))},
           {"id": "s-interview", "name": "면접",
            "steps": [{"scheduleId": "s-int-1", "title": "면접", "from": {"date": "2026-11-25", "time": "14:00"}, "to": null, "dateLabel": null}],
            "announcement": {"scheduleId": "s-interview", "title": "최종 발표", "from": {"date": "2026-12-02", "time": null}, "to": null, "dateLabel": null},
            "status": \(status(2))}],
           "currentStageId": \(current ? "\"s-code\"" : "null"), "awaitingResult": \(current),
           "next": \(current ? #"{"kind": "ANNOUNCEMENT", "scheduleId": "s-code", "at": {"date": "2026-11-19", "time": null}}"# : "null")},
         "period": {"from": {"date": "2026-12-16", "time": null}, "to": {"date": "2027-04-15", "time": null}},
         "schedules": \(bootcampSchedules)}
        """
    }

    private static let hiddenTimeline = """
      {"activityId": "ac000000-0000-4000-8000-000000000001",
       "trackChoice": {"required": true, "groups": \(trackGroups), "trackIds": [], "myTrackIds": null, "mine": false},
       "datesHidden": true,
       "selection": {"stages": [
         {"id": "s-doc", "name": "서류", "steps": [], "announcement": null, "status": null},
         {"id": "s-code", "name": "코딩테스트", "steps": [], "announcement": null, "status": null},
         {"id": "s-interview", "name": "면접", "steps": [], "announcement": null, "status": null}],
         "currentStageId": null, "awaitingResult": false, "next": null},
       "period": null, "schedules": []}
      """
  }
#endif
