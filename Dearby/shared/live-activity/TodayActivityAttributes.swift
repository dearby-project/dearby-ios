import ActivityKit
import Foundation

// 잠금 화면의 진행 중 표시(계약 02 "잠금 화면의 진행 중 표시", 2026-11-17)가 앱과 위젯 확장 사이에 주고받는 값.
// 이 파일은 앱과 위젯 확장(DearbyWidgets) 둘 다 컴파일한다(프로젝트의 동기화 폴더 예외). 그래서 앱의 다른 타입을 쓰지 않는다.
// 시점(시작 전 · 진행 중 · 끝남)은 상태에 실린 항목의 시각으로 위젯이 그릴 때마다 스스로 계산한다:
// 앱이 매번 갱신하지 않아도 남은 시간(`Text(timerInterval:)`)은 흐르고, 다음 시점에 `staleDate`가 와서 다시 그려지면 지금 · 다음이 바뀐다.

/// 오늘 대상 활동 하나의 라이브 액티비티. 활동 id · 이름은 바뀌지 않고(대상이 바뀌면 끝내고 새로 띄운다) 항목은 상태에 싣는다
/// (담기 · 시간표 바뀜 · 회차 예외로 항목이 바뀌어도 끝내지 않고 고칠 수 있게)
nonisolated struct TodayActivityAttributes: ActivityAttributes {
  nonisolated struct ContentState: Codable, Hashable, Sendable {
    /// 오늘의 내 항목(시작 순). 시간표가 없는 일정은 전체 시간 하나가 한 항목이다
    var items: [TodayActivityItem]
    /// 앱이 마지막 일정이 끝난 것을 보고 끝낸 상태("끝났어요")
    var isFinished: Bool

    init(items: [TodayActivityItem], isFinished: Bool = false) {
      self.items = items.sorted { $0.start < $1.start }
      self.isFinished = isFinished
    }
  }

  let activityID: String
  let activityName: String

  /// 누르면 갈 곳: 그 활동의 오늘 "내 일정"(앱의 `DeepLink`가 `activities/{id}/timetable`을 받는다)
  var url: URL? { URL(string: "dearby://activities/\(activityID)/timetable") }

  /// 좁은 다이나믹 아일랜드의 활동 이름 첫 글자
  var initial: String { activityName.first.map { String($0).uppercased() } ?? "D" }
}

/// 오늘의 항목 하나. 고를 것이 남은 시간대는 제목 없이 개수만 싣는다(계약: 고르는 화면이 아닌 곳에서는 고를 항목의 제목을 보이지 않는다)
nonisolated struct TodayActivityItem: Codable, Hashable, Sendable {
  /// 항목 제목. 고를 것이 남은 시간대면 nil
  var title: String?
  /// 고를 것이 남은 시간대의 항목 수
  var choiceCount: Int?
  var isBreak: Bool
  var start: Date
  var end: Date
  /// 장소 이름(온라인이면 nil일 수 있다)
  var place: String?
  var online: Bool

  var isChoice: Bool { choiceCount != nil }

  /// 줄에 쓰는 제목: `고를 항목 3개` · `쉬는 시간 · 점심` · 항목 제목. 시간표가 없는 일정에 제목도 없으면 `일정`
  var displayTitle: String {
    if let choiceCount { return "고를 항목 \(choiceCount)개" }
    let title = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if isBreak { return title.isEmpty ? "쉬는 시간" : "쉬는 시간 · \(title)" }
    return title.isEmpty ? "일정" : title
  }

  /// 장소 줄: 장소 이름, 온라인이면 `온라인`, 둘 다면 `장소 · 온라인`
  var placeText: String? {
    let place = place?.trimmingCharacters(in: .whitespacesAndNewlines)
    let parts = [place?.isEmpty == false ? place : nil, online ? "온라인" : nil].compactMap { $0 }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}

/// 한 시각에서 본 오늘
nonisolated enum TodayActivityPhase: Hashable, Sendable {
  /// 첫 항목 시작 전
  case before
  /// 첫 항목 시작부터 마지막 항목 끝까지(항목 사이의 빈 시간 포함)
  case live
  /// 마지막 항목이 끝났다
  case ended
}

nonisolated struct TodayActivitySnapshot: Hashable, Sendable {
  let phase: TodayActivityPhase
  /// 지금 진행 중인 항목(진행 중일 때만. 겹치면 먼저 시작한 것)
  let current: TodayActivityItem?
  /// 다음에 시작하는 항목(시작 전이면 첫 항목)
  let next: TodayActivityItem?
  /// 남은 시간을 셀 시각: 시작 전이면 첫 시작, 진행 중이면 다음 시작(없으면 지금 항목의 끝)
  let countdownTarget: Date?
  /// 이 그림이 맞지 않게 되는 다음 시각(지금 항목의 끝 · 다음 시작 가운데 이른 것). 상태의 `staleDate`로 쓴다
  let nextChange: Date?
}

extension TodayActivityAttributes.ContentState {
  /// 첫 항목의 시작
  var start: Date? { items.map(\.start).min() }
  /// 마지막 항목의 끝
  var end: Date? { items.map(\.end).max() }

  /// `now`에서 본 시점 · 지금 · 다음. 위젯이 그릴 때마다, 앱이 갱신 · 끝내기를 정할 때 같은 계산을 쓴다
  func snapshot(at now: Date) -> TodayActivitySnapshot {
    guard let start, let end, !isFinished, now < end else {
      return TodayActivitySnapshot(
        phase: .ended, current: nil, next: nil, countdownTarget: nil, nextChange: nil)
    }
    let next = items.first { $0.start > now }
    if now < start {
      return TodayActivitySnapshot(
        phase: .before, current: nil, next: next, countdownTarget: start, nextChange: start)
    }
    let current = items.first { $0.start <= now && now < $0.end }
    let changes = [current?.end, next?.start].compactMap { $0 }
    return TodayActivitySnapshot(
      phase: .live, current: current, next: next,
      countdownTarget: next?.start ?? current?.end ?? end,
      nextChange: changes.min() ?? end)
  }
}
