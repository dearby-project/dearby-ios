#if DEBUG
  /// 시간표의 가짜 응답(서버 timetable.md의 예시 모양): 트랙 셋(1홀 · 2홀 · 3홀)인 하루짜리 컨퍼런스(11월 19일).
  /// 내 일정은 공통 키노트 · 클로징, 담은 세션(13:50은 둘을 담아 겹침), 점심 · 휴식, 비는 시간, 고를 것이 남은 시간대 둘이다.
  /// `DEARBY_FIXTURE_NOW=2026-11-19T11:00`이면 내 일정의 "지금"이 그 시각이다. `DEARBY_FIXTURE_TODAY=none`이면 홈에 오늘 카드가 없다
  extension DebugFixtures {
    static let timetableActivityID = "ac000000-0000-4000-8000-000000000005"

    static let timetableActivity = """
      {"id": "\(timetableActivityID)", "name": "테크 컨퍼런스 2026 겨울",
       "trackGroups": [{"id": "tg-track", "label": "TRACK", "name": "트랙", "icon": null,
         "tracks": [{"id": "tt-a", "name": "트랙 A"}, {"id": "tt-b", "name": "트랙 B"}, {"id": "tt-c", "name": "트랙 C"}]}]}
      """

    private static let halls = ["tt-a": "1홀", "tt-b": "2홀", "tt-c": "3홀"]

    private static func item(
      _ id: String, _ title: String, _ start: String, _ end: String, track: String? = nil,
      kind: String = "ITEM", picked: Bool = false, label: String? = nil, speaker: String? = nil
    ) -> String {
      let place = (track.flatMap { halls[$0] } ?? (kind == "BREAK" ? nil : "1홀")).map {
        #"{"name": "\#($0)", "address": null, "short": null, "lat": null, "lng": null}"#
      }
      let speakers =
        speaker.map {
          #"[{"name": "\#($0)", "affiliation": "Dearby", "bio": null, "imageUrl": null}]"#
        } ?? "[]"
      return """
        {"id": "\(id)", "kind": "\(kind)", "title": "\(title)", "description": \(kind == "BREAK" ? "null" : "\"\(title)에 대해 이야기해요.\""),
         "start": {"day": 0, "time": "\(start)"}, "end": {"day": 0, "time": "\(end)"},
         "startAt": {"date": "2026-11-19", "time": "\(start)"}, "endAt": {"date": "2026-11-19", "time": "\(end)"},
         "place": \(place ?? "null"), "online": false, "onlineUrl": null,
         "trackIds": [\(track.map { "\"\($0)\"" } ?? "")], "pickable": \(track != nil), "picked": \(picked),
         "tags": [], "label": \(label.map { "\"\($0)\"" } ?? "null"), "audience": null, "speakers": \(speakers), "sourceUrl": null}
        """
    }

    private static var timetableItems: [String] {
      [
        item("ti-keynote", "오프닝 키노트", "10:00", "10:40", label: "KEYNOTE", speaker: "김디어"),
        item("ti-a1", "주문 흐름을 다시 설계한 이야기", "10:50", "11:30", track: "tt-a", speaker: "이하린"),
        item(
          "ti-b1", "검색 품질을 숫자로 관리하기", "10:50", "11:30", track: "tt-b", picked: true, speaker: "박지호"),
        item("ti-c1", "디자인 시스템을 코드로 옮기기", "10:50", "11:30", track: "tt-c", speaker: "최도윤"),
        item("ti-a2", "배포를 하루 열 번으로 늘린 방법", "11:50", "12:30", track: "tt-a", speaker: "정민"),
        item("ti-b2", "추천 모델을 서비스에 올리기까지", "11:50", "12:30", track: "tt-b", speaker: "한결"),
        item("ti-c2", "접근성 검사를 자동화하기", "11:50", "12:30", track: "tt-c", speaker: "윤서"),
        item("ti-lunch", "점심", "12:30", "13:50", kind: "BREAK"),
        item(
          "ti-a3", "장애 대응을 연습하는 법", "13:50", "14:30", track: "tt-a", picked: true, speaker: "서준"),
        item(
          "ti-b3", "실험 플랫폼을 만든 이야기", "13:50", "14:30", track: "tt-b", picked: true, speaker: "지안"),
        item("ti-a4", "결제 시스템의 정합성 지키기", "14:50", "15:30", track: "tt-a", speaker: "다은"),
        item("ti-b4", "데이터 파이프라인 줄이기", "14:50", "15:30", track: "tt-b", speaker: "시우"),
        item("ti-c4", "앱 시작 시간을 절반으로", "14:50", "15:30", track: "tt-c", speaker: "하준"),
        item("ti-closing", "클로징 키노트", "16:00", "16:40", label: "KEYNOTE", speaker: "김디어"),
        item("ti-rest", "휴식", "15:30", "15:50", kind: "BREAK"),
      ]
    }

    static var timetable: String {
      """
      {"activityId": "\(timetableActivityID)", "view": "GRID", "tags": [], "participant": true, "pickedCount": 3,
       "sections": [{"scheduleId": null, "title": null,
         "from": {"date": "2026-11-19", "time": "10:00"}, "to": {"date": "2026-11-19", "time": "18:00"},
         "items": [\(timetableItems.joined(separator: ","))]}]}
      """
    }

    private static let entryTimes = [
      0: ("10:00", "10:40"), 2: ("10:50", "11:30"), 7: ("12:30", "13:50"),
      8: ("13:50", "14:30"), 9: ("13:50", "14:30"), 13: ("16:00", "16:40"),
      14: ("15:30", "15:50"),
    ]

    private static func entry(_ itemIndex: Int, overlapping: Bool = false) -> String {
      let item = timetableItems[itemIndex]
      let (start, end) = entryTimes[itemIndex] ?? ("10:00", "10:40")
      return """
        {"type": "ITEM", "start": {"day": 0, "time": "\(start)"}, "end": {"day": 0, "time": "\(end)"},
         "startAt": {"date": "2026-11-19", "time": "\(start)"}, "endAt": {"date": "2026-11-19", "time": "\(end)"},
         "item": \(item), "overlapping": \(overlapping), "count": null}
        """
    }

    private static func choice(_ start: String, _ end: String, _ count: Int) -> String {
      """
      {"type": "CHOICE", "start": {"day": 0, "time": "\(start)"}, "end": {"day": 0, "time": "\(end)"},
       "startAt": {"date": "2026-11-19", "time": "\(start)"}, "endAt": {"date": "2026-11-19", "time": "\(end)"},
       "item": null, "overlapping": null, "count": \(count)}
      """
    }

    private static var mineEntries: [String] {
      [
        entry(0), entry(2), choice("11:50", "12:30", 3), entry(7),
        entry(8, overlapping: true), entry(9, overlapping: true), choice("14:50", "15:30", 3),
        entry(14), entry(13),
      ]
    }

    private static func block(
      activityID: String = timetableActivityID, name: String = "테크 컨퍼런스 2026 겨울",
      scheduleID: String? = nil, title: String? = nil,
      date: String = "2026-11-19", from: String = "10:00", to: String = "18:00",
      overlapping: Bool = false, place: String = "코엑스 그랜드볼룸",
      exception: String = "",
      entries: [String]
    ) -> String {
      """
      {"activityId": "\(activityID)", "activityName": "\(name)", "scheduleId": \(scheduleID.map { "\"\($0)\"" } ?? "null"),
       "title": \(title.map { "\"\($0)\"" } ?? "null"),
       "from": {"date": "\(date)", "time": "\(from)"}, "to": {"date": "\(date)", "time": "\(to)"},
       "place": {"name": "\(place)", "address": null, "short": "서울 강남구", "lat": null, "lng": null},
       "onlineUrl": null, "overlapping": \(overlapping), "entries": [\(entries.joined(separator: ","))]\(exception)}
      """
    }

    static var timetableMine: String {
      """
      {"activityId": "\(timetableActivityID)", "pickedCount": 3, "blocks": [\(block(entries: mineEntries))]}
      """
    }

    static var todayTimetable: String {
      """
      {"date": "2026-11-19", "cards": [{"block": \(block(entries: mineEntries)), "state": "LIVE",
        "current": \(entry(2)), "next": \(choice("11:50", "12:30", 3))}]}
      """
    }

    static var weekTimetable: String {
      let bootcamp = bootcampActivityID
      return """
        {"from": "2026-11-16", "to": "2026-11-22", "blocks": [
          \(block(activityID: bootcamp, name: "개발 부트캠프 14기", scheduleID: "sc-regular", title: "정규 수업", date: "2026-11-18", from: "13:00", place: "강남 스터디룸", exception: #", "changed": true, "changedFields": ["from", "place"]"#, entries: [])),
          \(block(activityID: bootcamp, name: "개발 부트캠프 14기", scheduleID: "sc-regular", title: "정규 수업", date: "2026-11-20", place: "역삼 센터", exception: #", "cancelled": true"#, entries: [])),
          \(block(overlapping: true, entries: mineEntries)),
          \(block(activityID: bootcamp, name: "개발 부트캠프 14기", title: "멘토링", date: "2026-11-19", from: "11:00", to: "12:00", overlapping: true, exception: #", "holiday": {"from": "2026-11-19", "to": "2026-11-19", "name": "학교 축제"}"#, entries: [])),
          \(block(activityID: bootcamp, name: "개발 부트캠프 14기", scheduleID: "sc-makeup", title: "보강 수업", date: "2026-11-21", from: "10:00", to: "13:00", place: "역삼 센터", exception: #", "makeup": true"#, entries: []))]}
        """
    }
  }
#endif
