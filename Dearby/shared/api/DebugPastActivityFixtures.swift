#if DEBUG
  import Foundation

  /// 지난 활동 추가의 가짜 데이터(서버 participation.md "지난 활동 추가"의 응답 모양). `DEARBY_FIXTURE_PAST=records`일 때 내 활동 · 프로필 활동 기록에
  /// 개인 기록 · "참여했어요"(본인 기록) · 호스트 확인을 기다리는 요청이 섞여 나오고, 지난 활동 추가 화면의 검색 · 참여했어요 · 내 등록 요청이 이것으로 움직인다.
  /// `DEARBY_FIXTURE_PASTQUERY=SSAFY`면 검색어가 이미 들어 있다. 호스트가 연 활동은 `hostedIDs`
  nonisolated enum DebugPastActivityFixtures {
    /// 호스트가 연 활동(참여했어요가 확인 요청이 된다)
    static let hostedIDs: Set<String> = ["pa000000-0000-4000-8000-000000000003"]

    private struct Course {
      let id: String
      let name: String
      let program: String
      let kind: String
      let mode: String
      let organization: String
      let initial: String
      let from: String
      let to: String
    }

    private static let courses = [
      Course(
        id: "pa000000-0000-4000-8000-000000000001", name: "SSAFY 9기", program: "SSAFY",
        kind: "BOOTCAMP", mode: "PROGRAM", organization: "삼성전자", initial: "삼",
        from: "2023-07-03", to: "2023-12-15"),
      Course(
        id: "pa000000-0000-4000-8000-000000000002", name: "SSAFY 10기", program: "SSAFY",
        kind: "BOOTCAMP", mode: "PROGRAM", organization: "삼성전자", initial: "삼",
        from: "2024-01-08", to: "2024-06-28"),
      Course(
        id: "pa000000-0000-4000-8000-000000000003", name: "멋쟁이사자처럼 12기", program: "멋쟁이사자처럼",
        kind: "CLUB", mode: "PROGRAM", organization: "멋쟁이사자처럼", initial: "멋",
        from: "2024-03-01", to: "2024-12-31"),
      Course(
        id: "pa000000-0000-4000-8000-000000000004", name: "테크 컨퍼런스 2025", program: "테크 컨퍼런스",
        kind: "CONFERENCE", mode: "EVENT", organization: "삼성전자", initial: "삼",
        from: "2025-05-14", to: "2025-05-15"),
      Course(
        id: "pa000000-0000-4000-8000-000000000005", name: "SSAFY 코딩 스프린트 4기",
        program: "SSAFY 코딩 스프린트", kind: "HACKATHON", mode: "PROGRAM", organization: "삼성전자",
        initial: "삼", from: "2025-08-01", to: "2025-08-31"),
    ]

    private static func summaryJSON(_ course: Course) -> String {
      """
      {"id": "\(course.id)", "programId": "pp-\(course.id.suffix(2))", "name": "\(course.name)",
       "recruitment": {"from": null, "to": null},
       "period": {"from": {"date": "\(course.from)", "time": null}, "to": {"date": "\(course.to)", "time": null}},
       "place": null, "trackGroups": [], "recruitmentStatus": "CLOSED",
       "program": {"id": "pp-\(course.id.suffix(2))", "name": "\(course.program)", "kind": "\(course.kind)",
         "mode": "\(course.mode)", "description": null, "brandColor": null, "cover": null, "logo": null,
         "websiteUrl": null, "tags": [],
         "organization": {"id": "po-\(course.initial)", "name": "\(course.organization)", "logoUrl": null,
           "brandColor": null, "initial": "\(course.initial)", "ancestors": []},
         "activityCounts": null}}
      """
    }

    // MARK: 검색

    static func search(_ query: String) -> [ActivitySummary] {
      let found = courses.filter {
        query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)
          || $0.program.localizedCaseInsensitiveContains(query)
      }
      return found.map { DebugFixtures.decode(summaryJSON($0), as: ActivitySummary.self) }
    }

    // MARK: 내 활동

    /// 내 활동 한 줄. `kind`가 `ACTIVITY`인 줄
    private static func recordJSON(
      _ course: Course, status: String, approval: String?, attended: Bool, confirmation: Bool,
      completed: Bool, requestedCompletion: Bool = false
    ) -> String {
      let selection =
        approval == "PENDING" ? "REMAINING" : (approval == "REJECTED" ? "FAILED" : "DONE")
      return """
        {"activityId": "\(course.id)", "saveType": "APPLIED", "trackIds": [],
         "savedAt": "2026-11-17T10:00:00+09:00", "status": "\(status)", "selectionStatus": "\(selection)",
         "endReason": \(status == "ENDED" ? "\"PERIOD_OVER\"" : "null"),
         "currentStageId": null, "next": null, "date": "\(course.from)",
         "resolved": {"place": null, "eligibility": [], "preferredEligibility": [], "fee": null, "benefits": [],
           "period": {"from": {"date": "\(course.from)", "time": null}, "to": {"date": "\(course.to)", "time": null}},
           "schedules": []},
         "approvalStatus": \(approval.map { "\"\($0)\"" } ?? "null"),
         "activity": \(summaryJSON(course)),
         "completion": \(completed ? #"{"completedAt": "2026-11-17T01:00:00Z", "recordedBy": "SELF"}"# : "null"),
         "kind": "ACTIVITY", "selfRecorded": \(approval == nil || confirmation), "attendedAt": \(attended ? "\"2026-11-17T01:00:00Z\"" : "null"),
         "confirmationRequest": \(confirmation), "requestedCompletion": \(requestedCompletion), "personal": null}
        """
    }

    /// 개인 기록 한 줄
    private static func personalJSON(
      id: String, name: String, organization: String, kind: String, from: String, to: String?,
      completed: Bool, request: String, reason: String? = nil
    ) -> String {
      let status: String =
        to == nil
        ? "PARTICIPATING"
        : (to! < "2026-11" ? "ENDED" : "PARTICIPATING")
      return """
        {"activityId": null, "saveType": "APPLIED", "trackIds": [], "savedAt": "2026-11-17T10:00:00+09:00",
         "status": "\(status)", "selectionStatus": "DONE", "endReason": \(status == "ENDED" ? "\"PERIOD_OVER\"" : "null"),
         "currentStageId": null, "next": null, "date": "\(from)-01",
         "resolved": {"place": null, "eligibility": [], "preferredEligibility": [], "fee": null, "benefits": [],
           "period": {"from": {"date": "\(from)-01", "time": null}, "to": null}, "schedules": []},
         "approvalStatus": null, "activity": null,
         "completion": \(completed ? #"{"completedAt": "2026-11-17T01:00:00Z", "recordedBy": "SELF"}"# : "null"),
         "kind": "PERSONAL", "selfRecorded": true, "attendedAt": null, "confirmationRequest": false,
         "requestedCompletion": false,
         "personal": {"id": "\(id)", "name": "\(name)", "organization": null, "organizationName": "\(organization)",
           "kind": "\(kind)", "from": "\(from)", "to": \(to.map { "\"\($0)\"" } ?? "null"),
           "url": null, "completed": \(completed), "requestStatus": "\(request)",
           "reason": \(reason.map { "\"\($0)\"" } ?? "null")}}
        """
    }

    private static var personalRecords: [String] {
      [
        personalJSON(
          id: "pr-1", name: "코드잇 해커톤 2024", organization: "코드잇", kind: "HACKATHON",
          from: "2024-03", to: "2024-04", completed: false, request: "PENDING"),
        personalJSON(
          id: "pr-2", name: "서울시 청년 창업 아카데미", organization: "서울특별시", kind: "BOOTCAMP",
          from: "2025-02", to: "2025-05", completed: true, request: "REJECTED",
          reason: "같은 이름의 활동이 이미 있어요. 그 활동에서 참여했어요를 눌러 주세요"),
        personalJSON(
          id: "pr-3", name: "오픈소스 컨트리뷰톤 2026", organization: "한국정보화진흥원", kind: "CONTEST",
          from: "2026-09", to: nil, completed: false, request: "PENDING"),
      ]
    }

    static func entries(for query: MyActivitiesStore.Query) -> [MyActivityEntry] {
      if case .home = query { return [] }
      let json = [
        recordJSON(
          courses[0], status: "ENDED", approval: nil, attended: true, confirmation: false,
          completed: true),
        personalRecords[0],
        recordJSON(
          courses[2], status: "AWAITING_CONFIRMATION", approval: "PENDING", attended: false,
          confirmation: true,
          completed: false, requestedCompletion: true),
        personalRecords[1],
        personalRecords[2],
      ]
      let page = DebugFixtures.decode(
        "{\"items\": [\(json.joined(separator: ","))], \"totalCount\": \(json.count)}",
        as: MyActivityPage.self)
      return page.entries
    }

    /// "참여했어요"를 누른 뒤 서버가 돌려줄 내 활동(호스트가 연 활동이면 확인 요청)
    static func attended(_ activity: ActivitySummary, completed: Bool) -> MyActivity {
      let course = courses.first { $0.id == activity.id } ?? courses[0]
      let hosted = hostedIDs.contains(activity.id)
      return DebugFixtures.decode(
        recordJSON(
          course, status: "ENDED", approval: hosted ? "PENDING" : nil, attended: !hosted,
          confirmation: hosted, completed: completed && !hosted, requestedCompletion: completed),
        as: MyActivity.self)
    }

    // MARK: 내 등록 요청

    static func requests() -> [PastActivityRequest] {
      let linked = """
        {"id": "pr-4", "name": "SW 마에스트로 14기", "organization": null, "organizationName": "과학기술정보통신부",
         "kind": "BOOTCAMP", "from": "2023-05", "to": "2023-11", "url": null, "completed": true,
         "status": "LINKED", "activityId": "pa000000-0000-4000-8000-000000000001",
         "activity": {"id": "pa000000-0000-4000-8000-000000000001", "name": "14기",
           "program": {"id": "pp-01", "name": "SW 마에스트로"}},
         "reason": null, "createdAt": "2026-11-10T01:00:00Z"}
        """
      var items = DebugFixtures.decode(
        "{\"items\": [\(linked)]}", as: PastActivityRequestList.self
      ).items
      let personals = personalRecords.compactMap {
        try? APIClient.decoder().decode(MyActivityEntry.self, from: Data($0.utf8)).personal
      }
      items =
        personals.map { record in
          let value = record.value
          return PastActivityRequest(record: value, activity: nil, createdAt: nil)
        } + items
      return items
    }
  }
#endif
