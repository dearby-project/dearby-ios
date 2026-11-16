import Foundation

// 쉬는 날(서버 activity.md "쉬는 날과 회차 예외", 계약 02 "쉬는 날과 보강"). 회차 예외 · 보강 표시는 일정 응답에 붙어 오고
// (`ActivitySchedule.exceptions` · `makeup`), 쉬는 날만 따로 된 주소(`GET /v1/activities/{id}/holidays`, 토큰 없이)다

/// 활동 전체의 쉬는 날 하루나 기간. 쉬는 날에는 반복 일정의 회차가 나오지 않는다(반복이 아닌 일정은 그대로)
nonisolated struct ActivityHoliday: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let from: CalendarDay
  /// 하루면 `from`과 같다
  let to: CalendarDay
  let name: String?

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    from = try Self.day(container, .from)
    to =
      try container.decodeIfPresent(String.self, forKey: .to) == nil
      ? from : Self.day(container, .to)
    name = try container.decodeIfPresent(String.self, forKey: .name)
  }

  /// 그날이 이 쉬는 날 안인지
  func contains(_ day: CalendarDay) -> Bool {
    from.days(until: day) >= 0 && day.days(until: to) >= 0
  }

  private static func day(
    _ container: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys
  ) throws -> CalendarDay {
    let text = try container.decode(String.self, forKey: key)
    guard let day = CalendarDay(isoDate: text) else {
      throw DecodingError.dataCorruptedError(
        forKey: key, in: container, debugDescription: "yyyy-MM-dd 날짜가 아닙니다: \(text)")
    }
    return day
  }

  private enum CodingKeys: String, CodingKey {
    case id, from, to, name
  }
}

/// `GET /v1/activities/{id}/holidays`. 겹침(`overlaps`)은 호스트에게 알리는 것이라 읽지 않는다
nonisolated struct ActivityHolidayList: Decodable, Sendable {
  let holidays: [ActivityHoliday]
}
