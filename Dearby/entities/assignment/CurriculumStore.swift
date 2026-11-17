import DearbyCore
import Foundation
import Observation

/// 활동의 챕터와 내 과제(서버 assignment.md). 챕터는 누구나(`GET …/chapters`), 과제는 확정된 참가자만(`GET …/assignments`,
/// 아니면 409 `NOT_PARTICIPANT`라 과제 없이 챕터만 보인다). 내기 · 거두기(`PUT · DELETE /v1/assignment-submissions/{id}`)도 여기서 한다
@Observable
final class CurriculumStore {
  let activityID: String
  private(set) var chapters: [ActivityChapter] = []
  private(set) var assignments: [ActivityAssignment] = []
  private(set) var isLoaded = false
  private(set) var isSending = false
  @ObservationIgnored private var generation = 0

  init(activityID: String) {
    self.activityID = activityID
  }

  var isEmpty: Bool { chapters.isEmpty && assignments.isEmpty }

  func load(using session: SessionStore) async {
    generation += 1
    let started = generation
    #if DEBUG
      if DebugFixtures.isOn {
        if activityID == DebugFixtures.curriculumActivityID {
          chapters =
            DebugFixtures.decode(DebugFixtures.chapters, as: ActivityChapterList.self)
            .chapters
          assignments =
            DebugFixtures.decode(
              DebugFixtures.assignments, as: ActivityAssignmentList.self
            ).items
        }
        isLoaded = true
        return
      }
    #endif
    let id = activityID
    let signedIn = session.userID != nil
    async let chapterList = Self.chapters(id, signedIn: signedIn, using: session)
    async let assignmentList = Self.assignments(id, signedIn: signedIn, using: session)
    let (fetchedChapters, fetchedAssignments) = await (chapterList, assignmentList)
    guard started == generation else { return }
    chapters = fetchedChapters?.chapters ?? []
    // 호스트로 본 목록(`host: true`)은 참가자 화면에 쓰지 않는다(호스트 편집은 웹 · 어드민)
    assignments = fetchedAssignments.flatMap { $0.host ? nil : $0.items } ?? []
    isLoaded = true
  }

  private static func chapters(_ id: String, signedIn: Bool, using session: SessionStore) async
    -> ActivityChapterList?
  {
    let request = APIRequest(method: .get, path: "/v1/activities/\(id)/chapters")
    if signedIn, let list = try? await session.send(request, as: ActivityChapterList.self) {
      return list
    }
    return try? await session.sendPublic(request, as: ActivityChapterList.self)
  }

  private static func assignments(_ id: String, signedIn: Bool, using session: SessionStore) async
    -> ActivityAssignmentList?
  {
    guard signedIn else { return nil }
    return try? await session.send(
      APIRequest(method: .get, path: "/v1/activities/\(id)/assignments"))
  }

  func assignment(_ id: String) -> ActivityAssignment? {
    assignments.first { $0.id == id }
  }

  /// 낸다(`body`) 또는 거둔다(nil). 서버가 돌려준 과제로 바꾼다
  func submit(_ body: AssignmentSubmissionBody?, assignmentID: String, using session: SessionStore)
    async throws
  {
    isSending = true
    defer { isSending = false }
    #if DEBUG
      if DebugFixtures.isOn { return }
    #endif
    let path = "/v1/assignment-submissions/\(assignmentID)"
    let updated: ActivityAssignment =
      if let body {
        try await session.send(APIRequest(method: .put, path: path, body: body))
      } else {
        try await session.send(APIRequest(method: .delete, path: path))
      }
    if let index = assignments.firstIndex(where: { $0.id == updated.id }) {
      assignments[index] = updated
    }
  }

  /// 지금의 챕터: 오늘이 기간 안인 챕터, 없으면 다음에 시작하는 챕터(계약 "진행 중인 챕터")
  func currentChapterID(today: CalendarDay = .today()) -> String? {
    AssignmentLabels.currentChapterID(chapters, today: today)
  }

  static func failureMessage(for error: Error) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.code == "ASSIGNMENT_CLOSED": "마감이 지나 낼 수 없어요"
    case let error as APIError where error.code == "ASSIGNMENT_NOT_OPEN": "아직 낼 수 있는 때가 아니에요"
    case let error as APIError where error.code == "NOT_PARTICIPANT": "참가가 확정된 뒤에 낼 수 있어요"
    case let error as APIError where error.status == 404: "없어진 과제예요"
    case let error as APIError where error.status == 400: "링크는 https 주소로, 메모는 500자까지 적어 주세요"
    default: "과제를 내지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }
}

/// 과제의 글
nonisolated enum AssignmentLabels {
  /// 지금의 챕터: 오늘이 기간 안인 챕터, 없으면 다음에 시작하는 챕터(계약 "진행 중인 챕터")
  static func currentChapterID(_ chapters: [ActivityChapter], today: CalendarDay = .today())
    -> String?
  {
    let dated = chapters.compactMap { chapter -> (String, CalendarDay, CalendarDay)? in
      guard let from = chapter.period.from?.day else { return nil }
      return (chapter.id, from, chapter.period.to?.day ?? from)
    }
    if let now = dated.first(where: { $0.1.days(until: today) >= 0 && today.days(until: $0.2) >= 0 }
    ) {
      return now.0
    }
    return dated.filter { today.days(until: $0.1) > 0 }.min { $0.1.days(until: $1.1) > 0 }?.0
  }

  static func statusText(_ status: String?) -> String? {
    switch status {
    case "NOT_SUBMITTED": "아직 안 냄"
    case "SUBMITTED": "냈어요"
    case "LATE": "늦게 냈어요"
    case "MISSED": "내지 않았어요"
    default: nil
    }
  }

  static func isDone(_ status: String?) -> Bool { status == "SUBMITTED" || status == "LATE" }

  /// 마감까지 남은 시간(`D-4` · `4시간 후`). 지났으면 nil
  static func dday(_ assignment: ActivityAssignment, now: Date = .now) -> String? {
    countdownText(
      now: Int64(now.timeIntervalSince1970),
      target: Int64(assignment.dueDate.timeIntervalSince1970)
    ).map { DayCount.badge($0, what: "마감") }
  }

  /// `12월 22일 (화) 23:30`
  static func dueText(_ assignment: ActivityAssignment, today: CalendarDay = .today()) -> String {
    ActivityLabels.momentText(assignment.dueAt, today: today)
  }
}
