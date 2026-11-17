import Foundation

/// 홈 참가 중 카드의 한 줄 "3주차 과제 4개 중 1개를 냈어요"의 재료(웹 · Android와 같은 규칙).
/// `chapter`는 지금 챕터의 이름(`3주차`, 챕터가 없으면 nil), `total` · `submitted`는 그 챕터(없으면 활동 전체)의 과제 수와 낸 수,
/// `nextDue`는 아직 내지 않은 과제 가운데 가장 가까운 마감이다
nonisolated struct ActivityTasks: Hashable, Sendable {
  let chapter: String?
  let total: Int
  let submitted: Int
  let nextDue: Date?

  /// 내 과제와 챕터로 만든다. 과제가 없으면 nil
  static func of(
    assignments: [ActivityAssignment], chapters: [ActivityChapter], today: CalendarDay = .today(),
    now: Date = .now
  ) -> ActivityTasks? {
    guard !assignments.isEmpty else { return nil }
    let currentID = AssignmentLabels.currentChapterID(chapters, today: today)
    let current = chapters.first { $0.id == currentID }
    let inChapter = assignments.filter { $0.chapterId != nil && $0.chapterId == currentID }
    let group = inChapter.isEmpty ? assignments : inChapter
    let name =
      inChapter.isEmpty
      ? nil
      : current.flatMap {
        ActivityLabels.nonEmpty(
          $0.name.split(separator: "·", maxSplits: 1).first.map {
            $0.trimmingCharacters(in: .whitespaces)
          })
      }
    let nextDue =
      assignments
      .filter { !AssignmentLabels.isDone($0.status) && $0.dueDate >= now }
      .map(\.dueDate).min()
    return ActivityTasks(
      chapter: name, total: group.count,
      submitted: group.count(where: { AssignmentLabels.isDone($0.status) }),
      nextDue: nextDue)
  }
}

/// 홈 참가 중 카드의 과제 줄(활동 id별). 카드마다 챕터와 내 과제를 받고(`CurriculumStore`), 과제가 없는 활동(이벤트 · 수집한 활동 · 챕터 없음)은 줄이 없다.
/// 받지 못해도 카드는 다음 일정 줄로 그린다
@Observable
final class MyActivityTasksStore {
  private(set) var tasks: [String: ActivityTasks] = [:]
  @ObservationIgnored private var generation = 0

  /// `activityIDs`의 과제를 다시 받는다(홈이 내 활동을 받을 때마다)
  func load(activityIDs: [String], using session: SessionStore) async {
    generation += 1
    let started = generation
    // 카드마다 따로 받는다(서로 기다리지 않는다)
    let requests = activityIDs.map { id in
      Task {
        let store = CurriculumStore(activityID: id)
        await store.load(using: session)
        return ActivityTasks.of(assignments: store.assignments, chapters: store.chapters)
      }
    }
    var found: [String: ActivityTasks] = [:]
    for (id, request) in zip(activityIDs, requests) {
      if let tasks = await request.value { found[id] = tasks }
    }
    guard started == generation else { return }
    tasks = found
  }

  func reset() {
    generation += 1
    tasks = [:]
  }
}
