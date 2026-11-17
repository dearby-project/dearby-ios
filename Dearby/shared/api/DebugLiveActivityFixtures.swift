#if DEBUG
  import Foundation

  /// 라이브 액티비티를 시뮬레이터에서 띄워 볼 오늘(`DEARBY_FIXTURE_LIVE`). 지금 시각(서울)을 기준으로 항목 넷을 놓는다:
  /// 키노트(40분) → 고를 항목 3개(40분) → 점심(쉬는 시간 60분) → 담은 세션(40분).
  ///
  /// | 값 | 첫 항목 시작 | 보이는 것 |
  /// | --- | --- | --- |
  /// | `before` | 40분 뒤 | 시작 전(1시간 안이라 바로 뜬다) |
  /// | `scheduled` | 1시간 2분 뒤 | 시작을 1시간 전(2분 뒤)으로 예약한다. 그때 알림과 함께 뜬다 |
  /// | `live` | 20분 전 | 진행 중(지금 키노트, 다음 고를 항목 3개) |
  /// | `ended` | 3시간 12분 전 | 끝남(떠 있던 표시를 "끝났어요"로 끝낸다) |
  extension DebugFixtures {
    static func liveToday(_ phase: String, now: Date = .now) -> String {
      let offset =
        switch phase {
        case "scheduled": 62
        case "live": -20
        case "ended": -192
        default: 40
        }
      // 분 단위로 내린 지금
      let base = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 60).rounded(.down) * 60)
      func at(_ minutes: Int) -> String {
        let date = base.addingTimeInterval(TimeInterval((offset + minutes) * 60))
        let parts = CalendarDay.seoul.dateComponents([.hour, .minute], from: date)
        let time = String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        return #"{"date": "\#(CalendarDay.today(now: date).isoDate)", "time": "\#(time)"}"#
      }
      func relative(_ minutes: Int) -> String {
        let date = base.addingTimeInterval(TimeInterval((offset + minutes) * 60))
        let parts = CalendarDay.seoul.dateComponents([.hour, .minute], from: date)
        return String(
          format: #"{"day": 0, "time": "%02d:%02d"}"#, parts.hour ?? 0, parts.minute ?? 0)
      }
      func item(_ id: String, _ title: String, _ kind: String, _ place: String?) -> String {
        let place = place.map {
          #"{"name": "\#($0)", "address": null, "short": null, "lat": null, "lng": null}"#
        }
        return """
          {"id": "\(id)", "kind": "\(kind)", "title": "\(title)", "description": null,
           "start": {"day": 0, "time": "00:00"}, "end": {"day": 0, "time": "00:40"},
           "place": \(place ?? "null"), "online": false, "trackIds": [], "pickable": false,
           "picked": false, "tags": [], "speakers": []}
          """
      }
      func entry(_ from: Int, _ to: Int, item: String?, count: Int? = nil) -> String {
        """
        {"type": "\(item == nil ? "CHOICE" : "ITEM")", "start": \(relative(from)), "end": \(relative(to)),
         "startAt": \(at(from)), "endAt": \(at(to)), "item": \(item ?? "null"),
         "overlapping": false, "count": \(count.map(String.init) ?? "null")}
        """
      }
      let entries = [
        entry(0, 40, item: item("lv-keynote", "오프닝 키노트", "ITEM", "1홀")),
        entry(50, 90, item: nil, count: 3),
        entry(90, 150, item: item("lv-lunch", "점심", "BREAK", nil)),
        entry(150, 190, item: item("lv-search", "검색 품질을 숫자로 관리하기", "ITEM", "2홀")),
      ]
      let (state, current, next) =
        switch phase {
        case "live": ("LIVE", entries[0], entries[1])
        case "ended": ("ENDED", "null", "null")
        default: ("BEFORE", "null", entries[0])
        }
      return """
        {"date": "\(CalendarDay.today(now: base).isoDate)", "cards": [{"block": {
          "activityId": "\(timetableActivityID)", "activityName": "테크 컨퍼런스 2026 겨울",
          "scheduleId": null, "title": null, "from": \(at(0)), "to": \(at(190)),
          "place": {"name": "코엑스 그랜드볼룸", "address": null, "short": "서울 강남구", "lat": null, "lng": null},
          "onlineUrl": null, "overlapping": false, "entries": [\(entries.joined(separator: ","))]},
          "state": "\(state)", "current": \(current), "next": \(next)}]}
        """
    }
  }
#endif
