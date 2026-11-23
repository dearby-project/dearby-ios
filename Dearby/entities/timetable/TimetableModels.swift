import Foundation

// 시간표 응답 모델(서버 timetable.md). 항목의 시각은 "며칠째의 몇 시"(`{day, time}`)이고, 날짜로 옮긴 값(`startAt` · `endAt`)은
// 전체 시간의 시작 날짜를 모르면 null이다

/// 며칠째(0부터)의 몇 시
nonisolated struct TimetableMoment: Decodable, Hashable, Sendable {
  let day: Int
  let time: ClockTime

  /// 0일째 00:00부터 센 분(같은 전체 시간 안의 순서와 격자의 위치)
  var minutes: Int { day * 24 * 60 + time.hour * 60 + time.minute }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    day = try container.decodeIfPresent(Int.self, forKey: .day) ?? 0
    let text = try container.decode(String.self, forKey: .time)
    guard let time = ClockTime(text: text) else {
      throw DecodingError.dataCorruptedError(
        forKey: .time, in: container, debugDescription: "HH:mm 시각이 아닙니다: \(text)")
    }
    self.time = time
  }

  private enum CodingKeys: String, CodingKey {
    case day, time
  }
}

nonisolated struct TimetableSpeaker: Decodable, Hashable, Sendable {
  let name: String
  let affiliation: String?
  let bio: String?
  let imageUrl: String?
}

/// 시간표 항목 하나. `kind`가 `BREAK`면 쉬는 시간(제목과 시각만)
nonisolated struct TimetableItem: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let kind: String
  let title: String
  let description: String?
  let start: TimetableMoment
  let end: TimetableMoment
  let startAt: ActivityMoment?
  let endAt: ActivityMoment?
  let place: ActivityPlace?
  let online: Bool
  /// 볼 수 있는 사람에게만 실린다(확정된 참가자 · 호스트)
  let onlineUrl: String?
  /// 대상 구분 항목. 비면 공통 항목
  let trackIds: [String]
  /// 골라 담는 항목인지
  let pickable: Bool
  var picked: Bool
  let tags: [String]
  /// 공통 항목에서 트랙 이름 자리에 보일 글(`KEYNOTE`)
  let label: String?
  let audience: String?
  let speakers: [TimetableSpeaker]
  let sourceUrl: String?

  var isBreak: Bool { kind == "BREAK" }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    kind = try container.decodeIfPresent(String.self, forKey: .kind) ?? "ITEM"
    title = try container.decode(String.self, forKey: .title)
    description = try container.decodeIfPresent(String.self, forKey: .description)
    start = try container.decode(TimetableMoment.self, forKey: .start)
    end = try container.decode(TimetableMoment.self, forKey: .end)
    startAt = try container.decodeIfPresent(ActivityMoment.self, forKey: .startAt)
    endAt = try container.decodeIfPresent(ActivityMoment.self, forKey: .endAt)
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    online = try container.decodeIfPresent(Bool.self, forKey: .online) ?? false
    onlineUrl = try container.decodeIfPresent(String.self, forKey: .onlineUrl)
    trackIds = try container.decodeIfPresent([String].self, forKey: .trackIds) ?? []
    pickable = try container.decodeIfPresent(Bool.self, forKey: .pickable) ?? false
    picked = try container.decodeIfPresent(Bool.self, forKey: .picked) ?? false
    tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
    label = try container.decodeIfPresent(String.self, forKey: .label)
    audience = try container.decodeIfPresent(String.self, forKey: .audience)
    speakers = try container.decodeIfPresent([TimetableSpeaker].self, forKey: .speakers) ?? []
    sourceUrl = try container.decodeIfPresent(String.self, forKey: .sourceUrl)
  }

  private enum CodingKeys: String, CodingKey {
    case id, kind, title, description, start, end, startAt, endAt, place, online, onlineUrl,
      trackIds, pickable, picked, tags, label, audience, speakers, sourceUrl
  }
}

/// 전체 시간 하나(활동의 전체 시간이면 `scheduleId` · `title`이 nil)와 그 항목
nonisolated struct TimetableSection: Decodable, Hashable, Sendable {
  let scheduleId: String?
  let title: String?
  let from: ActivityMoment?
  let to: ActivityMoment?
  var items: [TimetableItem]
}

/// `GET /v1/activities/{id}/timetable`("전체" 보기)
nonisolated struct ActivityTimetable: Decodable, Hashable, Sendable {
  let activityId: String
  /// 호스트가 고른 기본 보기(`GRID` · `LIST`)
  let view: String
  let tags: [String]
  /// 보는 사람이 확정된 참가자인지("내 일정"이 있고 담을 수 있다)
  let participant: Bool
  let pickedCount: Int
  var sections: [TimetableSection]
}

/// 내 일정의 한 줄: 내 항목(`ITEM`)이거나 고를 것이 남은 시간대(`CHOICE`, 제목 없이 개수만)
nonisolated struct TimetableEntry: Decodable, Hashable, Sendable {
  let type: String
  let start: TimetableMoment?
  let end: TimetableMoment?
  let startAt: ActivityMoment?
  let endAt: ActivityMoment?
  let item: TimetableItem?
  let overlapping: Bool?
  let count: Int?

  var isChoice: Bool { type == "CHOICE" }
}

/// 전체 시간 하나(내 일정 · 내 시간표 · 오늘 카드의 칸)
nonisolated struct TimetableBlock: Decodable, Hashable, Sendable {
  let activityId: String
  let activityName: String
  let scheduleId: String?
  let title: String?
  let from: ActivityMoment?
  let to: ActivityMoment?
  let place: ActivityPlace?
  let onlineUrl: String?
  let overlapping: Bool
  let entries: [TimetableEntry]
  /// 반복 일정의 이 회차만 고쳤다("이 일정만"). 바꾼 값은 이미 `title` · `from` · `to` · `place` · `onlineUrl`에 들어 있다
  let changed: Bool
  /// 바꾼 칸의 이름(`title` · `from` · `to` · `place` · `onlineUrl`)
  let changedFields: [String]
  /// 취소한 회차(내 시간표에만 온다. 오늘 카드에는 오지 않는다). 시각 · 제목은 일정 그대로다
  let cancelled: Bool
  /// 보강으로 표시한 일정
  let makeup: Bool
  /// 칸이 시작하는 날이 쉬는 날이면 그 쉬는 날(반복이 아닌 일정 · 활동 기간의 칸만. 반복 회차는 쉬는 날에 생기지 않는다)
  let holiday: BlockHoliday?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    activityId = try container.decode(String.self, forKey: .activityId)
    activityName = try container.decode(String.self, forKey: .activityName)
    scheduleId = try container.decodeIfPresent(String.self, forKey: .scheduleId)
    title = try container.decodeIfPresent(String.self, forKey: .title)
    from = try container.decodeIfPresent(ActivityMoment.self, forKey: .from)
    to = try container.decodeIfPresent(ActivityMoment.self, forKey: .to)
    place = try container.decodeIfPresent(ActivityPlace.self, forKey: .place)
    onlineUrl = try container.decodeIfPresent(String.self, forKey: .onlineUrl)
    overlapping = try container.decodeIfPresent(Bool.self, forKey: .overlapping) ?? false
    entries = try container.decodeIfPresent([TimetableEntry].self, forKey: .entries) ?? []
    changed = try container.decodeIfPresent(Bool.self, forKey: .changed) ?? false
    changedFields = try container.decodeIfPresent([String].self, forKey: .changedFields) ?? []
    cancelled = try container.decodeIfPresent(Bool.self, forKey: .cancelled) ?? false
    makeup = try container.decodeIfPresent(Bool.self, forKey: .makeup) ?? false
    holiday = try container.decodeIfPresent(BlockHoliday.self, forKey: .holiday)
  }

  private enum CodingKeys: String, CodingKey {
    case activityId, activityName, scheduleId, title, from, to, place, onlineUrl, overlapping,
      entries, changed, changedFields, cancelled, makeup, holiday
  }
}

/// 칸이 걸친 쉬는 날(서버 timetable.md "회차 예외"의 `holiday`)
nonisolated struct BlockHoliday: Decodable, Hashable, Sendable {
  let from: String
  let to: String
  let name: String?
}

/// `GET /v1/activities/{id}/timetable/mine`
nonisolated struct MyActivityTimetable: Decodable, Hashable, Sendable {
  let activityId: String
  let pickedCount: Int
  let blocks: [TimetableBlock]
}

/// `GET /v1/timetables/me?from=&to=`
nonisolated struct MyWeekTimetable: Decodable, Hashable, Sendable {
  let from: String
  let to: String
  let blocks: [TimetableBlock]
}

/// 오늘 카드 하나
nonisolated struct TodayTimetableCard: Decodable, Hashable, Sendable {
  let block: TimetableBlock
  /// `BEFORE` · `LIVE` · `ENDED`
  let state: String
  let current: TimetableEntry?
  let next: TimetableEntry?

  var isLive: Bool { state == "LIVE" }
}

/// `GET /v1/timetables/me/today`
nonisolated struct TodayTimetable: Decodable, Hashable, Sendable {
  let date: String
  let cards: [TodayTimetableCard]
}

/// `PUT /v1/timetable-picks/{itemId}`. `replacedItemIds`는 같은 시간대여서 서버가 대신 뺀 내가 담은 항목,
/// `overlapItemIds`는 겹치지만 빼지 않은 공통 · 내 트랙 항목
nonisolated struct TimetablePickResult: Decodable, Sendable {
  let itemId: String
  let picked: Bool
  let overlapItemIds: [String]
  let replacedItemIds: [String]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    itemId = try container.decode(String.self, forKey: .itemId)
    picked = try container.decode(Bool.self, forKey: .picked)
    overlapItemIds = try container.decodeIfPresent([String].self, forKey: .overlapItemIds) ?? []
    replacedItemIds = try container.decodeIfPresent([String].self, forKey: .replacedItemIds) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case itemId, picked, overlapItemIds, replacedItemIds
  }
}

/// 시간표 화면이 쓰는 활동의 몇 칸(이름과 격자의 가로가 되는 구분). `GET /v1/activities/{id}`에서 이것만 읽는다
nonisolated struct TimetableActivity: Decodable, Hashable, Sendable {
  let id: String
  let name: String
  let trackGroups: [ActivityTrackGroup<TrackChoiceTrack>]
}
