#if DEBUG
  import Foundation

  /// 홈의 지원 중 · 참가 중 카드를 보는 가짜 내 활동(`GET /v1/my-activities`, 서버 participation.md의 예시 모양). `DEARBY_FIXTURE_MINE=home`일 때만 쓴다.
  /// 발견 가짜 줄의 활동(`discoverLines`)을 활동 칸으로 쓴다:
  /// * 02 삼성휴먼테크논문대상: 선발 3단계(서류 · 코딩테스트 발표 · 면접)이고 지금 단계는 둘째, 다음 일정이 3일 뒤 발표
  /// * 03 Apple Developer Academy: 앱 참여 승인 대기(`승인 대기` 알약)
  /// * 01 개발 부트캠프 14기: 참가 중, 챕터 · 과제가 있다(`DebugCurriculumFixtures`: 3주차 과제 4개 중 1개를 냄)
  /// * 08 AI 해커톤: 참가 중, 과제 없이 다음 일정만
  /// * 05 테크 컨퍼런스: 참가 중(오늘 카드에는 이 활동이 나온다. 오늘 카드의 `종류 · 주최` 줄을 채우려는 것이고 오늘 카드가 있으면 참가 중 묶음에서는 빠진다)
  /// `DEARBY_FIXTURE_TODAY=none`이면 오늘 카드가 없는 모습이다
  extension DebugFixtures {
    static var homeMyActivities: String {
      let items = [
        item(
          "02", status: "SELECTING", selection: "REMAINING",
          currentStage: DebugFixtures.value("STAGEQ") == nil ? "h-announce" : "h-doc",
          recruiting: false, place: "온라인",
          next:
            #"{"type": "SCHEDULE", "scheduleId": "h-announce", "at": {"date": "2026-11-20", "time": null}}"#,
          schedules: [
            schedule("h-doc", "서류 심사", "2026-11-07", asks: DebugFixtures.value("STAGEQ") != nil),
            schedule("h-announce", "코딩테스트 발표", "2026-11-20"),
            schedule("h-interview", "면접", "2026-11-28"),
          ]),
        item(
          "03", status: "SELECTING", selection: "REMAINING", approval: "PENDING", next: nil,
          schedules: []),
        item(
          "01", status: "PARTICIPATING", selection: "DONE",
          next:
            #"{"type": "SCHEDULE", "scheduleId": "h-main", "at": {"date": "2026-11-21", "time": "14:00"}}"#,
          schedules: [
            schedule("h-doc2", "면접", "2026-10-28"),
            schedule("h-ot", "OT", "2026-11-02", phase: "ACTIVITY"),
            schedule("h-main", "활동", "2026-11-09", phase: "ACTIVITY"),
          ]),
        item(
          "08", status: "PARTICIPATING", selection: "DONE",
          next: #"{"type": "PERIOD_START", "at": {"date": "2026-12-23", "time": "22:00"}}"#,
          schedules: [schedule("h-kick", "개강", "2026-12-23", phase: "ACTIVITY")]),
        item("05", status: "PARTICIPATING", selection: "DONE", next: nil, schedules: []),
      ]
      return #"{"items": [\#(items.joined(separator: ","))], "totalCount": \#(items.count)}"#
    }

    private static func schedule(
      _ id: String, _ title: String, _ date: String, phase: String = "SELECTION",
      asks: Bool = false
    ) -> String {
      // `DEARBY_FIXTURE_STAGEQ=1`: 서류 단계가 지금 단계이고 발표가 지나 선발 결과 묻기가 뜬다(합격 · 불합격 선택지)
      let options =
        asks
        ? #"[{"id": "o-pass", "kind": "PASSED", "label": "합격"}, {"id": "o-fail", "kind": "FAILED", "label": "불합격"}]"#
        : "[]"
      return
        #"{"id": "\#(id)", "phase": "\#(phase)", "title": "\#(title)", "from": {"date": "\#(date)", "time": null}, "to": null, "dateLabel": null, "statusOptions": \#(options), "record": null}"#
    }

    private static func item(
      _ number: String, status: String, selection: String, approval: String? = nil,
      currentStage: String? = nil, recruiting: Bool = true, place: String? = nil, next: String?,
      schedules: [String]
    ) -> String {
      let place =
        place.map {
          #"{"name": "\#($0)", "address": null, "short": "\#($0)", "lat": null, "lng": null}"#
        } ?? "null"
      let id = "ac000000-0000-4000-8000-0000000000\(number)"
      guard
        let root = try? JSONSerialization.jsonObject(with: Data(discoverLines.utf8))
          as? [String: Any],
        let activities = root["items"] as? [[String: Any]],
        let activity = activities.first(where: { $0["id"] as? String == id }),
        let data = try? JSONSerialization.data(
          withJSONObject: activity.merging(recruiting ? [:] : ["recruitmentStatus": "CLOSED"]) {
            $1
          }),
        let activityJSON = String(data: data, encoding: .utf8)
      else { fatalError("가짜 발견 줄에 \(id)가 없습니다") }
      return """
        {"activityId": "\(id)", "saveType": "APPLIED", "trackIds": [], "savedAt": "2026-11-02T10:00:00+09:00",
         "status": "\(status)", "selectionStatus": "\(selection)", "endReason": null,
         "currentStageId": \(currentStage.map { "\"\($0)\"" } ?? "null"), "next": \(next ?? "null"),
         "date": "2026-11-19", "completion": null,
         "resolved": {"place": \(place), "eligibility": [], "preferredEligibility": [], "fee": null, "benefits": [],
           "period": {"from": null, "to": null}, "schedules": [\(schedules.joined(separator: ","))]},
         "approvalStatus": \(approval.map { "\"\($0)\"" } ?? "null"), "activity": \(activityJSON)}
        """
    }
  }
#endif
