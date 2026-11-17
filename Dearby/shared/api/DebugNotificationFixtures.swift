#if DEBUG
  /// 알림 목록 · 알림 설정의 가짜 응답(서버 notification.md · card-exchange.md "알림"의 예시 모양).
  /// `DEARBY_FIXTURE_NOTIFICATIONS=empty`면 목록이 빈다
  extension DebugFixtures {
    static let notifications = #"""
      {"items": [
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810010", "type": "NEW_RECRUITMENT", "subject": "SW 마에스트로",
         "message": "SW 마에스트로의 새 모집이 시작됐어요: SW 마에스트로 18기", "iconUrl": null, "thumbnailUrl": null,
         "activityId": "ac000000-0000-4000-8000-000000000004",
         "data": {"followed": "PROGRAM", "programId": "b0000000-0000-4000-8000-000000000004"},
         "createdAt": "2026-11-17T11:30:00+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810009", "type": "CLUB_REQUEST_RESULT", "subject": "테스트대 iOS 스터디",
         "message": "테스트대 iOS 스터디 동아리 등록을 마쳤어요", "iconUrl": null, "thumbnailUrl": null,
         "activityId": null, "data": {"clubRequestId": "c1000000-0000-4000-8000-000000000001",
           "result": "APPROVED", "organizationId": "0d250000-0000-4000-8000-000000000003"},
         "createdAt": "2026-11-17T11:00:00+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810007", "type": "OCCURRENCE_CANCELLED", "subject": "개발 부트캠프 14기",
         "message": "개발 부트캠프 14기 11월 20일 정규 수업 일정이 취소됐어요", "iconUrl": null, "thumbnailUrl": null,
         "activityId": "ac000000-0000-4000-8000-000000000001",
         "data": {"scheduleId": "sc-regular", "date": "2026-11-20"},
         "createdAt": "2026-11-17T10:30:00+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810008", "type": "OCCURRENCE_SKIPPED", "subject": "개발 부트캠프 14기",
         "message": "개발 부트캠프 14기 11월 19일부터 쉬는 날이 생겼어요", "iconUrl": null, "thumbnailUrl": null,
         "activityId": "ac000000-0000-4000-8000-000000000001", "data": {},
         "createdAt": "2026-11-17T10:00:00+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810001", "type": "CARD_EXCHANGED", "subject": "하린",
         "message": "하린님이 명함을 줬어요", "iconUrl": null, "thumbnailUrl": null, "activityId": null,
         "data": {"kind": "GIVEN", "handle": "harin", "givenCardId": "50a0779a-3154-4eca-99b2-d0e344fde24e",
           "receivedCardId": "3d06a2bf-7862-4ed9-9901-0162a95e4559"},
         "createdAt": "2026-11-17T09:12:00+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810002", "type": "CARD_EXCHANGED", "subject": "가입하지 않은 사람",
         "message": "가입하지 않은 사람이 내 명함을 받았어요", "iconUrl": null, "thumbnailUrl": null,
         "activityId": null, "data": {"kind": "RECEIVED", "guest": "true",
           "givenCardId": "9e78474f-fc93-4af7-bf8f-63182a2b9670"},
         "createdAt": "2026-11-17T08:40:00+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810003", "type": "RECRUITMENT_OPENED", "subject": "SW 마에스트로 18기",
         "message": "SW 마에스트로 18기 모집이 시작됐어요", "iconUrl": null, "thumbnailUrl": null,
         "activityId": "ac000000-0000-4000-8000-000000000004", "data": {},
         "createdAt": "2026-11-16T10:00:00+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810004", "type": "STAGE_QUESTION", "subject": "SSAFY 17기",
         "message": "SSAFY 17기 서류 발표일이에요. 결과를 남겨 주세요", "iconUrl": null,
         "thumbnailUrl": null, "activityId": "ac000000-0000-4000-8000-000000000001",
         "data": {"scheduleId": "bbbbbbbb-0000-0000-0000-000000000001",
           "passedStatusOptionId": "4264aaaa-0000-0000-0000-000000000001",
           "failedStatusOptionId": "ec66aaaa-0000-0000-0000-000000000001", "round": "1"},
         "createdAt": "2026-11-13T19:58:49.84+09:00", "readAt": null},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810005", "type": "CARD_EXCHANGED", "subject": "지호",
         "message": "지호님이 내 명함을 받았어요", "iconUrl": null, "thumbnailUrl": null, "activityId": null,
         "data": {"kind": "RECEIVED", "handle": "jiho", "givenCardId": "50a0779a-3154-4eca-99b2-d0e344fde24f"},
         "createdAt": "2026-11-12T14:03:00+09:00", "readAt": "2026-11-12T15:00:00+09:00"},
        {"id": "26d5b2c0-d5e9-4fd7-9576-e459ab810006", "type": "NEW_RECRUITMENT",
         "subject": "대학생 연합 IT 창업 동아리",
         "message": "대학생 연합 IT 창업 동아리에서 겨울 정기 모집: 아주 긴 이름의 회차가 두 줄을 넘어가는 경우를 본다 모집을 열었어요",
         "iconUrl": null, "thumbnailUrl": null, "activityId": "ac000000-0000-4000-8000-000000000006",
         "data": {}, "createdAt": "2026-11-02T09:00:00+09:00", "readAt": "2026-11-02T12:00:00+09:00"}],
       "totalCount": 10}
      """#

    static let notificationSettings = """
      {"newRecruitment": true, "stageQuestion": false, "eventInProgress": true}
      """
  }
#endif
