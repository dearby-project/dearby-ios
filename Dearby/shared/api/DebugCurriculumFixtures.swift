#if DEBUG
  /// 챕터와 과제의 가짜 응답(서버 assignment.md의 예시 모양): 개발 부트캠프 14기(발견 가짜 줄의 첫 활동)의 주차 넷과 과제.
  /// 3주차(11월 16일 ~ 22일)가 지금의 챕터다
  extension DebugFixtures {
    static let curriculumActivityID = "ac000000-0000-4000-8000-000000000001"

    static let chapters = """
      {"chapters": [
        {"id": "ch-1", "name": "1주차 · 연결과 커넥션 풀", "scheduleIds": [], "assignmentIds": ["as-1", "as-2"],
         "period": {"from": {"date": "2026-11-02", "time": "22:00"}, "to": {"date": "2026-11-08", "time": "23:30"}}},
        {"id": "ch-2", "name": "2주차 · 템플릿 만들기", "scheduleIds": [], "assignmentIds": ["as-3"],
         "period": {"from": {"date": "2026-11-09", "time": "22:00"}, "to": {"date": "2026-11-15", "time": "23:30"}}},
        {"id": "ch-3", "name": "3주차 · 트랜잭션", "scheduleIds": [], "assignmentIds": ["as-4", "as-5", "as-6"],
         "period": {"from": {"date": "2026-11-16", "time": "22:00"}, "to": {"date": "2026-11-22", "time": "23:30"}}},
        {"id": "ch-4", "name": "4주차 · 선언적 트랜잭션", "scheduleIds": [], "assignmentIds": ["as-7"],
         "period": {"from": {"date": "2026-11-23", "time": "22:00"}, "to": {"date": "2026-11-29", "time": "23:30"}}}]}
      """

    private static func assignment(
      _ id: String, _ chapter: String?, _ title: String, due: String, status: String,
      opens: String? = nil, submitted: Bool = false, late: Bool = false, acceptLate: Bool = false
    ) -> String {
      let submission =
        submitted
        ? #"{"links": ["https://github.com/doyun/db-study/pull/\#(id.count)"], "memo": "구현하면서 막힌 곳을 적었어요", "submittedAt": "2026-11-17T09:00:00+09:00", "late": \#(late)}"#
        : "null"
      return """
        {"id": "\(id)", "activityId": "\(curriculumActivityID)", "chapterId": \(chapter.map { "\"\($0)\"" } ?? "null"),
         "title": "\(title)", "description": "\(title)를 직접 구현해 보세요. 테스트가 모두 통과하면 됩니다.",
         "howToSubmit": "저장소의 PR 주소를 내 주세요",
         "opensAt": \(opens.map { #"{"date": "\#($0)", "time": null}"# } ?? "null"),
         "dueAt": {"date": "\(due)", "time": "23:30"}, "acceptLate": \(acceptLate), "trackIds": [],
         "status": "\(status)", "submission": \(submission), "counts": null}
        """
    }

    static var assignments: String {
      let items = [
        assignment(
          "as-1", "ch-1", "커넥션 풀 만들기", due: "2026-11-08", status: "SUBMITTED", submitted: true),
        assignment(
          "as-2", "ch-1", "연결 누수 찾기", due: "2026-11-08", status: "LATE", submitted: true,
          late: true,
          acceptLate: true),
        assignment("as-3", "ch-2", "템플릿 메서드로 바꾸기", due: "2026-11-15", status: "MISSED"),
        assignment(
          "as-4", "ch-3", "트랜잭션이란?", due: "2026-11-22", status: "SUBMITTED", submitted: true),
        assignment("as-5", "ch-3", "트랜잭션 매니저 만들기", due: "2026-11-22", status: "NOT_SUBMITTED"),
        assignment("as-6", "ch-3", "롤백 규칙 구현", due: "2026-11-22", status: "NOT_SUBMITTED"),
        assignment(
          "as-7", "ch-4", "선언적 트랜잭션 적용", due: "2026-11-29", status: "NOT_SUBMITTED",
          opens: "2026-11-23"),
        assignment("as-8", nil, "자기소개 남기기", due: "2026-11-30", status: "NOT_SUBMITTED"),
      ]
      return #"{"host": false, "items": [\#(items.joined(separator: ","))]}"#
    }
  }
#endif
