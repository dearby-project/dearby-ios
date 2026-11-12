import Foundation

/// 내 활동 행의 진행 트랙(시안 ① · ⑧-0 · ㉗-a): 막대 + 단계 이름. 칸 규칙은 서버 계약에 없어 시안 예시로 정했다.
/// 칸은 [첫 칸(`지원`, 이벤트는 `등록`)] + 해석된 일정 중 `SELECTION`(서버 순서) + `ACTIVITY`(서버 순서)이고,
/// 선발 중 · 대기 중 · 참여 중이면서 앱 참여 신청이 아닌 행에만 있다(찜 · 끝남 · 승인 대기는 트랙 없음)
nonisolated enum MyActivityTrack {
  /// 한 번에 보이는 칸 수. 넘으면 보이는 창 뒤에 남은 칸 수를 `+N`으로 쓴다
  private static let visibleStages = 4

  enum State: Hashable, Sendable {
    /// 지난 칸(채움)
    case past
    /// 지금 칸(테두리)
    case current
    /// 남은 칸(회색)
    case upcoming
  }

  struct Stage: Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let state: State
  }

  struct Track: Hashable, Sendable {
    /// 보이는 칸
    let stages: [Stage]
    /// 보이는 창 뒤에 남은 칸 수
    let hiddenAfter: Int
  }

  /// - 선발 중: 모집 마감 전이면 첫 칸이 지금, 아니면 `currentStageId` 칸이 지금이고 앞은 지난 칸. 못 찾으면 지금 칸 없이 첫 칸만 지난 칸
  /// - 대기 중: 첫 칸과 선발 칸이 지난 칸, 활동 칸은 남은 칸
  /// - 참여 중: 첫 칸과 선발 칸이 지난 칸, 시작한 마지막 활동 칸이 지금(없으면 첫 활동 칸), 활동 칸이 없으면 모두 지난 칸
  /// 보이는 창은 지금 칸(없으면 첫 남은 칸, 그것도 없으면 마지막 칸)을 끝으로 하는 4칸이다
  static func track(_ item: MyActivity, now: Date = .now) -> Track? {
    guard item.approvalStatus == nil,
      let status = item.status, [.selecting, .waiting, .participating].contains(status)
    else { return nil }

    let schedules = item.resolved.schedules
    let selection = schedules.filter { $0.phase == .selection }
    let activity = schedules.filter { $0.phase == .activity }
    let firstTitle = item.activity.program.mode == "EVENT" ? "등록" : "지원"
    let ordered =
      [(id: "recruitment", title: firstTitle, from: ActivityMoment?.none)]
      + (selection + activity).map { (id: $0.id, title: $0.title, from: $0.from) }
    let selectionEnd = 1 + selection.count

    let current: Int?
    let pastEnd: Int
    switch status {
    case .selecting:
      if [.open, .upcoming].contains(item.activity.recruitmentStatus) {
        (current, pastEnd) = (0, 0)
      } else if let index = ordered.firstIndex(where: { $0.id == item.currentStageId }) {
        (current, pastEnd) = (index, index)
      } else {
        (current, pastEnd) = (nil, 1)
      }
    case .waiting:
      (current, pastEnd) = (nil, selectionEnd)
    default:
      if activity.isEmpty {
        (current, pastEnd) = (nil, ordered.count)
      } else {
        let started = (selectionEnd..<ordered.count).filter { index in
          guard let from = ordered[index].from else { return false }
          return from.day.date(at: from.time ?? .startOfDay) <= now
        }
        let index = started.last ?? selectionEnd
        (current, pastEnd) = (index, index)
      }
    }

    let anchor = current ?? (pastEnd < ordered.count ? pastEnd : ordered.count - 1)
    let start = max(0, anchor - (visibleStages - 1))
    let end = min(ordered.count, start + visibleStages)
    let visible = (start..<end).map { index in
      let state: State = index == current ? .current : (index < pastEnd ? .past : .upcoming)
      return Stage(id: ordered[index].id, title: ordered[index].title, state: state)
    }
    return Track(stages: visible, hiddenAfter: ordered.count - end)
  }

  /// 화면 읽기: `진행 지원 지남, 면접 현재, 발표 남음 외 1단계`
  static func spoken(_ track: Track) -> String {
    let stages = track.stages.map { stage in
      let word =
        switch stage.state {
        case .past: "지남"
        case .current: "현재"
        case .upcoming: "남음"
        }
      return "\(stage.title) \(word)"
    }
    let more = track.hiddenAfter > 0 ? " 외 \(track.hiddenAfter)단계" : ""
    return "진행 " + stages.joined(separator: ", ") + more
  }
}
