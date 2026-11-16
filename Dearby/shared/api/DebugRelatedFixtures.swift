#if DEBUG
  /// 관련 활동의 가짜 응답(서버 activity.md "관련 활동"의 예시 모양). 가짜 활동 첫 줄(개발 부트캠프 14기)은
  /// SW 마에스트로 시리즈를 관련 활동으로 골랐다(`related`, 지금 회차는 18기, 다른 호스트)
  extension DebugFixtures {
    /// 이 활동 · 시리즈를 고른 활동들. 가짜 활동 첫 줄과 SW 마에스트로 시리즈에만 있다
    static func relatingActivities(path: String) -> String? {
      switch path {
      case "/v1/activities/ac000000-0000-4000-8000-000000000001/related-activities":
        relatingToActivity
      case "/v1/programs/b0000000-0000-4000-8000-000000000004/related-activities":
        relatingToSeries
      default:
        nil
      }
    }

    /// 가짜 활동 줄의 프로그램(`GET /v1/programs/{id}`): 프로그램 화면을 가짜 상태로 그린다
    static func program(path: String) -> Program? {
      discoverPage.items.first { "/v1/programs/\($0.programId)" == path }?.program
    }

    /// 가짜 활동 줄 가운데 그 프로그램의 활동(`GET /v1/activities?programId=`)
    static func activities(programID: String) -> ActivityPage {
      let items = discoverPage.items.filter { $0.programId == programID }
      return ActivityPage(items: items, totalCount: items.count)
    }

    private static var discoverPage: ActivityPage { decode(discoverLines, as: ActivityPage.self) }

    private static let relatingToActivity = #"""
      {"items": [{"activity": {"id": "ac000000-0000-4000-8000-000000000008", "programId": "b0000000-0000-4000-8000-000000000008", "name": "AI 해커톤 2027", "recruitment": {"from": {"date": "2027-01-05", "time": null}, "to": {"date": "2027-01-20", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000008", "name": "AI 해커톤", "kind": "HACKATHON", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000004", "name": "AI"}, {"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}], "organization": {"id": "0a000000-0000-4000-8000-000000000001", "name": "삼성전자", "logoUrl": null, "brandColor": "#1428A0", "initial": "삼", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 2}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, "kind": "ACTIVITY", "sameHost": false}, {"activity": {"id": "ac000000-0000-4000-8000-000000000009", "programId": "b0000000-0000-4000-8000-000000000009", "name": "창업 경진대회 2027", "recruitment": {"from": {"date": "2027-01-12", "time": null}, "to": {"date": "2027-02-01", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000009", "name": "창업 경진대회", "kind": "CONTEST", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000003", "name": "창업"}, {"id": "f1000000-0000-4000-8000-000000000005", "name": "공모전"}], "organization": {"id": "0a000000-0000-4000-8000-000000000004", "name": "대학생 연합 IT 창업 동아리", "logoUrl": null, "brandColor": null, "initial": "대", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 1}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, "kind": "ACTIVITY", "sameHost": true}], "totalCount": 2}
      """#

    private static let relatingToSeries = #"""
      {"items": [{"activity": {"id": "ac000000-0000-4000-8000-000000000001", "programId": "b0000000-0000-4000-8000-000000000001", "name": "개발 부트캠프 14기", "recruitment": {"from": {"date": "2026-11-01", "time": null}, "to": {"date": "2026-11-19", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": {"name": "강남역 스터디룸", "address": null, "short": "서울 강남구", "lat": null, "lng": null}, "trackGroups": [], "recruitmentStatus": "OPEN", "program": {"id": "b0000000-0000-4000-8000-000000000001", "name": "개발 부트캠프", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 2, "upcoming": 1, "closed": 1}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, "kind": "SERIES", "sameHost": false}, {"activity": {"id": "ac000000-0000-4000-8000-000000000007", "programId": "b0000000-0000-4000-8000-000000000007", "name": "디자인 스프린트 캠프 3기", "recruitment": {"from": {"date": "2026-12-15", "time": null}, "to": {"date": "2026-12-31", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000007", "name": "디자인 스프린트 캠프", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000002", "name": "디자인"}], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 0}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, "kind": "SERIES", "sameHost": false}, {"activity": {"id": "ac000000-0000-4000-8000-000000000010", "programId": "b0000000-0000-4000-8000-000000000010", "name": "프로덕트 디자인 스쿨 2기", "recruitment": {"from": {"date": "2027-02-01", "time": null}, "to": {"date": "2027-02-20", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000010", "name": "프로덕트 디자인 스쿨", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000002", "name": "디자인"}], "organization": {"id": "0a000000-0000-4000-8000-000000000003", "name": "APPLE", "logoUrl": null, "brandColor": "#007F80", "initial": "A", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 0}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, "kind": "SERIES", "sameHost": true}], "totalCount": 3}
      """#
  }
#endif
