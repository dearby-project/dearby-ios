#if DEBUG
  /// 쉬는 날 · 회차 예외 · 보강의 가짜 응답(서버 activity.md "쉬는 날과 회차 예외"의 예시 모양).
  /// 개발 부트캠프(타임라인 · 내 시간표 가짜 데이터의 그 활동)의 정규 수업은 11월 18일이 바뀌고(13:00 ~ 18:00, 강남 스터디룸),
  /// 11월 20일과 오늘이 취소됐다. 11월 19일과 12월 24일 ~ 25일이 쉬는 날이고, 11월 21일에 보강 수업이 있다
  extension DebugFixtures {
    static let bootcampActivityID = "ac000000-0000-4000-8000-000000000001"

    /// 오늘 취소된 회차(홈의 오늘에 보이게). 다른 예외와 같은 날이면 넣지 않는다
    private static var todayCancellation: String {
      let today = CalendarDay.today().isoDate
      guard !["2026-11-18", "2026-11-20", "2026-12-18"].contains(today) else { return "" }
      return
        #"{"date": "\#(today)", "cancelled": true, "title": null, "fromTime": null, "toTime": null, "place": null, "onlineUrl": null},"#
    }

    static var bootcampSchedules: String {
      """
      [{"id": "sc-ot", "phase": "ACTIVITY", "title": "오리엔테이션", "from": {"date": "2026-12-14", "time": "19:00"},
        "to": {"date": "2026-12-14", "time": "21:00"}, "dateLabel": null, "statusOptions": [], "place": null,
        "onlineUrl": "https://example.com/ot", "repeat": null, "makeup": false, "exceptions": []},
       {"id": "sc-regular", "phase": "ACTIVITY", "title": "정규 수업", "from": {"date": "2026-11-16", "time": "10:00"},
        "to": {"date": "2026-11-16", "time": "18:00"}, "dateLabel": null, "statusOptions": [],
        "place": {"name": "역삼 센터", "address": null, "short": "서울 강남구", "lat": null, "lng": null}, "onlineUrl": null,
        "repeat": {"frequency": "WEEKLY", "interval": 1,
          "weekdays": ["MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY"], "monthly": null, "month": null,
          "until": "2027-04-15", "count": null, "skipDates": []},
        "makeup": false,
        "exceptions": [\(todayCancellation)
          {"date": "2026-11-18", "cancelled": false, "title": null, "fromTime": "13:00", "toTime": "18:00",
           "place": {"name": "강남 스터디룸", "address": null, "short": "서울 강남구", "lat": null, "lng": null}, "onlineUrl": null},
          {"date": "2026-11-20", "cancelled": true, "title": null, "fromTime": null, "toTime": null, "place": null, "onlineUrl": null},
          {"date": "2026-12-18", "cancelled": false, "title": "정규 수업 · 현직자 특강", "fromTime": null, "toTime": null,
           "place": null, "onlineUrl": "https://example.com/live"}]},
       {"id": "sc-makeup", "phase": "ACTIVITY", "title": "보강 수업", "from": {"date": "2026-11-21", "time": "10:00"},
        "to": {"date": "2026-11-21", "time": "13:00"}, "dateLabel": null, "statusOptions": [],
        "place": {"name": "역삼 센터", "address": null, "short": "서울 강남구", "lat": null, "lng": null}, "onlineUrl": null,
        "repeat": null, "makeup": true, "exceptions": []}]
      """
    }

    /// 쉬는 날. 시간표 가짜 데이터의 컨퍼런스에는 없다
    static func holidays(activityID: String) -> [ActivityHoliday] {
      guard activityID != timetableActivityID else { return [] }
      return decode(
        """
        {"holidays": [{"id": "h-festival", "from": "2026-11-19", "to": "2026-11-19", "name": "학교 축제"},
          {"id": "h-xmas", "from": "2026-12-24", "to": "2026-12-25", "name": "크리스마스 연휴"}],
         "overlaps": []}
        """, as: ActivityHolidayList.self
      ).holidays
    }

    /// 내 시간표 · 홈이 활동마다 받는 일정
    static func changeSchedules(activityID: String) -> [ActivitySchedule] {
      guard activityID == bootcampActivityID else { return [] }
      return decode(bootcampSchedules, as: [ActivitySchedule].self)
    }
  }
#endif
