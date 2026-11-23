import Foundation

// 맞춤 대기열 API의 모델(서버 recommendation.md "대기열" · "신호")

/// 대기열의 카드 한 장: 시리즈(프로그램) 하나(2026-11-23 계약 "카드 하나는 시리즈 하나입니다").
/// `activity`는 그 시리즈의 대표 활동(모집 중 → 모집 예정 → 가장 최근 기수)이고 `program`은 `activity.program`과 같은 값이다.
/// 서버가 읽을 때마다 대표를 다시 고르므로 카드의 `id`는 대표 활동이 아니라 시리즈 id다
nonisolated struct QueueItem: Decodable, Hashable, Identifiable, Sendable {
  let activity: ActivitySummary
  let program: Program
  /// 그 시리즈의 후보 활동 수(대표 포함, 1 이상). 2 이상이면 카드에 "기수 n개"를 보인다. 서버가 아직 안 주면 1
  let activityCount: Int
  /// 그 시리즈의 분야(붙인 순서). 분야 덜 보기는 여기서 고른 `id`를 보낸다
  let fields: [ProgramTag]
  /// 고른 이유 0~3개. 받은 그대로 칩으로 그린다(모르는 글도 그대로)
  let reasons: [String]
  /// 내가 대표 활동을 찜했는지(참가 기록이 `BOOKMARKED`). 서버가 옛 `liked`도 같은 값으로 준다
  var bookmarked: Bool
  /// 이 자리에 넣은 뒤 그 시리즈에 본 것으로 세는 반응을 남겼는지(이어 보기의 기준)
  var seen: Bool
  /// 내가 대표 활동에 "열리면 알림"을 걸었는지(모집 예정 카드의 단추). 서버가 아직 안 주면 false
  var recruitmentAlert: Bool
  /// 내가 이 시리즈를 팔로우했는지(모집 마감 · 끝난 카드의 단추). 서버가 아직 안 주면 false
  var programFollowed: Bool

  var id: String { program.id }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activity = try container.decode(ActivitySummary.self, forKey: .activity)
    program = try container.decodeIfPresent(Program.self, forKey: .program) ?? activity.program
    activityCount = max(try container.decodeIfPresent(Int.self, forKey: .activityCount) ?? 1, 1)
    fields = try container.decodeIfPresent([ProgramTag].self, forKey: .fields) ?? []
    reasons = try container.decodeIfPresent([String].self, forKey: .reasons) ?? []
    bookmarked =
      try container.decodeIfPresent(Bool.self, forKey: .bookmarked)
      ?? container.decodeIfPresent(Bool.self, forKey: .liked) ?? false
    seen = try container.decodeIfPresent(Bool.self, forKey: .seen) ?? false
    recruitmentAlert =
      try container.decodeIfPresent(Bool.self, forKey: .recruitmentAlert) ?? false
    programFollowed = try container.decodeIfPresent(Bool.self, forKey: .programFollowed) ?? false
  }

  private enum CodingKeys: String, CodingKey {
    case activity, program, activityCount, fields, reasons, bookmarked, liked, seen,
      recruitmentAlert,
      programFollowed
  }
}

nonisolated extension QueueItem {
  /// 카드 둘째 줄의 대표 활동 이름: 시리즈 이름으로 시작하면 그 뒤만(`백엔드 부트캠프 11기` → `11기`),
  /// 남는 게 없거나 다르게 시작하면 활동 이름 그대로
  var representativeName: String {
    let name = activity.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let series = program.name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !series.isEmpty, name.hasPrefix(series) else { return name }
    let rest = name.dropFirst(series.count)
      .trimmingCharacters(in: CharacterSet(charactersIn: " ·-–—:").union(.whitespacesAndNewlines))
    return rest.isEmpty ? name : rest
  }
}

/// 오늘(서울)의 묶음(`GET /v1/discover/queue`, `POST /v1/discover/queue/refill`의 응답)
nonisolated struct QueueBundle: Decodable, Sendable {
  let date: String
  var items: [QueueItem]
  /// 프로필이나 기록을 썼는지. `false`면 마감이 가까운 순이다
  let personalized: Bool

  /// `totalCount` · `seen`은 읽지 않고 `items`에서 센다(서버가 읽을 때마다 거른 목록과 늘 같다)
  private enum CodingKeys: String, CodingKey {
    case date, items, personalized
  }
}

/// 카드에서 남기는 반응(서버 `kind`)
nonisolated enum QueueSignal: String, Sendable {
  /// 찜(북마크). 서버 신호가 아니라 `PUT /v1/bookmarks/{activityId}`로 보낸다(취소는 `DELETE`). 찜은 본 것으로 센다
  case bookmark = "BOOKMARK"
  /// 관심 없어요: 그 시리즈를 다시 보여 주지 않는다(시리즈 숨기기와 같은 결과, 대표 활동 id로 보낸다)
  case dismiss = "DISMISS"
  /// ⋯ "{분야} 분야 덜 보기"(`tagId`와 함께). 그 카드는 목록에서 빠진다(계약 02)
  case lessField = "LESS_FIELD"
  /// ⋯ "이 시리즈 숨기기": 시리즈 전체가 빠진다(대표 활동 id로 보낸다)
  case hideProgram = "HIDE_PROGRAM"
  /// ⋯ "지원 자격이 안 돼요": 대표 활동만 빠지고, 시리즈에 다른 후보가 있으면 카드는 다음 대표로 남는다
  case ineligible = "INELIGIBLE"
  /// 화면이 저절로: 카드를 넘길 때 3초를 넘게 봤다
  case complete = "COMPLETE"
  /// 화면이 저절로: 카드를 넘길 때 3초 안이었다
  case skipEarly = "SKIP_EARLY"
  /// 화면이 저절로: 카드나 ⓘ를 눌러 프로그램 화면을 봤다. 본 수에 세지 않는다
  case openDetail = "OPEN_DETAIL"

  /// 본 것으로 세는 반응(서버 "이어 보기")
  var countsAsSeen: Bool { self != .openDetail }

  /// 카드를 묶음에서 빼는 반응. 자격 안 됨은 시리즈에 다른 후보가 없을 때(`activityCount == 1`)만 뺀다.
  /// 후보가 더 있으면 카드가 다음 대표로 남으니 서버 묶음을 다시 받아 바꾼다(`MatchQueueModel.react`)
  func removesCard(of item: QueueItem) -> Bool {
    switch self {
    case .dismiss, .hideProgram, .lessField: true
    case .ineligible: item.activityCount <= 1
    default: false
    }
  }
}

nonisolated struct QueueSignalBody: Encodable, Sendable {
  let activityId: String
  let kind: String
  let tagId: String?
}
