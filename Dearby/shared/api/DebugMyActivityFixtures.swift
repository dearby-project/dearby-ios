#if DEBUG
  import Foundation

  /// 활동 상세의 내 기록(`GET /v1/my-activities/{id}`)의 가짜 응답. `DEARBY_FIXTURE_MINE=applied`면 발견 가짜 줄의 첫 활동을
  /// 지원함으로 담은 모습이다(서류는 본인이 합격으로 기록, 코딩테스트 발표는 아직). 서버 participation.md "내 활동"의 예시 모양
  extension DebugFixtures {
    /// 캘린더 구독 주소(서버 calendar-feed.md의 예시 모양)
    static let calendarFeed = """
      {"url": "https://api.dearby.wid.io.kr/v1/calendar-feeds/Qy3fixture0000000000000000000000000000000000.ics",
       "webcalUrl": "webcal://api.dearby.wid.io.kr/v1/calendar-feeds/Qy3fixture0000000000000000000000000000000000.ics",
       "createdAt": "2026-11-16T09:05:12.881748Z"}
      """

    static func myActivity(activityID: String) -> String? {
      let mine = value("MINE")
      let completed = mine == "completed"
      guard mine == "applied" || completed,
        let root = try? JSONSerialization.jsonObject(with: Data(discoverLines.utf8))
          as? [String: Any],
        let items = root["items"] as? [[String: Any]],
        let activity = items.first(where: { $0["id"] as? String == activityID }),
        let activityData = try? JSONSerialization.data(withJSONObject: activity),
        let activityJSON = String(data: activityData, encoding: .utf8)
      else { return nil }
      return """
        {"activityId": "\(activityID)", "saveType": "APPLIED", "trackIds": [],
         "savedAt": "2026-11-02T10:00:00+09:00", "status": "\(completed ? "PARTICIPATING" : "SELECTING")",
         "selectionStatus": "\(completed ? "DONE" : "REMAINING")",
         "endReason": null, "currentStageId": \(completed ? "null" : "\"s-code\""), "next": null, "date": "2026-11-19",
         "completion": \(completed ? #"{"completedAt": "2026-11-16T16:03:37.75Z", "recordedBy": "SELF"}"# : "null"),
         "resolved": {"place": null, "eligibility": [], "preferredEligibility": [], "fee": null, "benefits": [],
           "period": {"from": null, "to": null},
           "schedules": [
             {"id": "s-doc", "phase": "SELECTION", "title": "서류 발표", "from": {"date": "2026-11-07", "time": null},
              "to": null, "dateLabel": null,
              "statusOptions": [{"id": "o-doc-pass", "kind": "PASSED", "label": "합격"},
                {"id": "o-doc-fail", "kind": "FAILED", "label": "불합격"}],
              "record": {"statusOptionId": "o-doc-pass", "kind": "PASSED", "label": "합격",
                "recordedAt": "2026-11-07T18:00:00+09:00"}},
             {"id": "s-code-1", "phase": "SELECTION", "title": "코딩테스트", "from": {"date": "2026-11-15", "time": "14:00"},
              "to": {"date": "2026-11-15", "time": "16:00"}, "dateLabel": null, "statusOptions": [], "record": null},
             {"id": "s-code", "phase": "SELECTION", "title": "코딩테스트 발표", "from": {"date": "2026-11-19", "time": null},
              "to": null, "dateLabel": null,
              "statusOptions": [{"id": "o-code-pass", "kind": "PASSED", "label": "합격"},
                {"id": "o-code-fail", "kind": "FAILED", "label": "불합격"}],
              "record": null}]},
         "approvalStatus": null, "activity": \(activityJSON)}
        """
    }
  }
#endif
