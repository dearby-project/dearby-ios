#if DEBUG
  /// 캘린더 파일의 가짜 응답(서버 calendar-feed.md "파일로 받기"의 모양): 반복 일정 하나와 일정 하나
  extension DebugFixtures {
    static let calendarFile = """
      BEGIN:VCALENDAR\r
      VERSION:2.0\r
      PRODID:-//Dearby//Calendar//KO\r
      CALSCALE:GREGORIAN\r
      BEGIN:VEVENT\r
      UID:sc-ot@dearby\r
      DTSTAMP:20261117T000000Z\r
      DTSTART;TZID=Asia/Seoul:20261214T190000\r
      DTEND;TZID=Asia/Seoul:20261214T210000\r
      SUMMARY:오리엔테이션 · 개발 부트캠프 14기\r
      LOCATION:https://example.com/ot\r
      TRANSP:TRANSPARENT\r
      END:VEVENT\r
      BEGIN:VEVENT\r
      UID:sc-regular@dearby\r
      DTSTAMP:20261117T000000Z\r
      DTSTART;TZID=Asia/Seoul:20261216T100000\r
      DTEND;TZID=Asia/Seoul:20261216T180000\r
      RRULE:FREQ=WEEKLY;INTERVAL=1;WKST=SU;BYDAY=MO,TU,WE,TH,FR;UNTIL=20270415T145959Z\r
      SUMMARY:정규 수업 · 개발 부트캠프 14기\r
      LOCATION:역삼 센터\r
      TRANSP:TRANSPARENT\r
      END:VEVENT\r
      END:VCALENDAR\r

      """
  }
#endif
