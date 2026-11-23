#if DEBUG
  import Foundation

  /// 시뮬레이터에서 로그인 없이 화면을 확인하려고 넣는 가짜 상태(Debug 빌드에만 들어간다. Release에는 이 파일이 통째로 빠진다).
  /// 실행할 때 환경 변수 `DEARBY_FIXTURES=1`을 주면 켜진다(`SIMCTL_CHILD_DEARBY_FIXTURES=1 xcrun simctl launch …`).
  /// 켜지면 세션은 토큰 없는 가짜 사용자가 되어 로그인한 사용자용 요청이 서버로 나가지 않고(`SessionError.signedOut`),
  /// 프로필 · 명함 · 받은 명함 저장소는 아래 JSON(서버 문서의 예시 모양)을 서버 응답과 같은 해석기로 읽어 쓴다.
  /// 그 밖의 값은 `DEARBY_FIXTURE_<이름>`으로 준다: `SCREEN`(따로 띄울 화면), `TAB`, `MODE`(`scan`), `QR`(`redeemed` · `failed`)
  nonisolated enum DebugFixtures {
    private static let environment = ProcessInfo.processInfo.environment

    static let isOn = environment["DEARBY_FIXTURES"] == "1"

    static func value(_ name: String) -> String? {
      isOn ? environment["DEARBY_FIXTURE_\(name)"] : nil
    }

    static func decode<Value: Decodable>(_ json: String, as type: Value.Type = Value.self) -> Value
    {
      do {
        return try APIClient.decoder().decode(Value.self, from: Data(json.utf8))
      } catch {
        fatalError("가짜 데이터를 읽지 못했습니다: \(error)")
      }
    }

    static let userID = "fixture-user"

    static let profile = """
      {"handle": "doyun", "name": "도윤", "job": null, "jobPublic": true,
       "bio": "iOS와 온디바이스 AI를 만들어요.", "bioPublic": false,
       "socialLinks": [{"type": "github", "username": "doyun", "url": null, "public": true},
         {"type": "linkedin", "username": "doyun-kim", "url": null, "public": false}],
       "links": [{"url": "https://doyun.dev", "title": "블로그", "public": true}],
       "contacts": [
         {"type": "email", "value": "doyun@example.com", "externalId": null, "public": false, "verified": true},
         {"type": "phone", "value": "010-1234-5678", "externalId": null, "public": false, "verified": null},
         {"type": "instagram", "value": "doyun.dev", "externalId": null, "public": true, "verified": null},
         {"type": "discord", "value": "doyun", "externalId": "175928847299117063", "public": false, "verified": null}],
       "joinedAt": "2026-10-20T01:47:09.112816+09:00", "imageUrl": null, "employmentStatus": "EMPLOYED",
       "currentJobs": [{"organization": {"id": "0858a1c2-0000-4000-8000-000000000001", "name": "삼성전자",
           "logoUrl": null, "brandColor": null, "initial": "삼",
           "ancestors": [{"id": "66850000-0000-4000-8000-000000000002", "name": "삼성", "logoUrl": null,
             "brandColor": null, "initial": "삼"}], "verified": true},
         "job": {"id": "c2417b0e-0000-4000-8000-000000000003", "name": "iOS",
           "ancestors": [{"id": "115f0000-0000-4000-8000-000000000004", "name": "개발"}]},
         "rank": {"id": "e4a20000-0000-4000-8000-000000000005", "name": "선임",
           "ancestors": [{"id": "7d100000-0000-4000-8000-000000000006", "name": "회사"}]}}],
       "desiredJobs": [{"id": "fb6b0000-0000-4000-8000-000000000007", "name": "PM",
         "ancestors": [{"id": "50980000-0000-4000-8000-000000000008", "name": "기획 · PM"}]}],
       "jobSeeking": true, "realName": "김도윤"}
      """

    static let projects = """
      {"items": [{"id": "6f1c0d7e-0000-4000-8000-000000000009", "name": "모아", "from": "2025-03",
        "to": null, "relatedApps": [], "gitHubRepositories": []}]}
      """

    static let cards = """
      {"items": [
        {"id": "ada9188d-d5ea-4234-b5b3-1b3580083005", "name": "기본", "default": true,
         "items": [{"kind": "REAL_NAME", "ref": null}, {"kind": "CONTACT", "ref": "email"}],
         "createdAt": "2026-11-16T15:54:15.680214+09:00"},
        {"id": "7c64f073-3891-4c6b-9ffe-50173c90fcc7", "name": "업무용", "default": false,
         "items": [{"kind": "REAL_NAME", "ref": null},
           {"kind": "CURRENT_JOB", "ref": "0858a1c2-0000-4000-8000-000000000001:c2417b0e-0000-4000-8000-000000000003"},
           {"kind": "SOCIAL_LINK", "ref": "linkedin"}, {"kind": "LINK", "ref": "https://doyun.dev"},
           {"kind": "CONTACT", "ref": "email"},
           {"kind": "PROJECT", "ref": "6f1c0d7e-0000-4000-8000-000000000009"}],
         "createdAt": "2026-11-16T15:55:15.680214+09:00"},
        {"id": "d3bb654a-60fe-419f-823b-38afee649bfe", "name": "개발 행사용", "default": false,
         "items": [], "createdAt": "2026-11-16T15:56:15.680214+09:00"}]}
      """

    /// 받은 명함. 목록과 하나 보기에 같은 것을 쓴다(첫 줄은 많이 받은 명함, 둘째는 거둔 뒤처럼 늘 보이는 것만, 셋째는 긴 글)
    static let receivedCards = """
      {"items": [
        {"id": "3d06a2bf-7862-4ed9-9901-0162a95e4559", "metAt": "2026-11-16T16:17:56.567595+09:00",
         "source": "QR",
         "activity": {"id": "86d00000-0000-4000-8000-00000000000a", "programId": "79c6", "name": "1일차",
           "program": {"id": "79c6", "name": "테크 컨퍼런스 2026", "kind": "CONFERENCE"}},
         "memo": "온디바이스 AI 세션 뒤에 이야기 나눔.\\n다음 주에 커피챗 하기로 함",
         "givenCard": {"id": "7ea96e9a-c06e-4463-b919-7e4ed125c72a", "cardId": "7c64f073-3891-4c6b-9ffe-50173c90fcc7",
           "cardName": "업무용", "givenAt": "2026-11-16T23:10:05.059806+09:00"},
         "profile": {"handle": "harin", "name": "하린", "job": null, "bio": "제품을 만드는 디자이너예요.",
           "socialLinks": [{"type": "github", "username": "harin", "url": null},
             {"type": "linkedin", "username": "harin-jung", "url": null}],
           "links": [{"url": "https://harin.design", "title": "포트폴리오"}],
           "contacts": [
             {"type": "email", "value": "harin@example.com", "externalId": null, "verified": true},
             {"type": "phone", "value": "010-9876-5432", "externalId": null, "verified": null},
             {"type": "instagram", "value": "harin.design", "externalId": null, "verified": null},
             {"type": "discord", "value": "harin", "externalId": "175928847299117064", "verified": null}],
           "imageUrl": null, "employmentStatus": "EMPLOYED",
           "currentJobs": [{"organization": {"id": "0858a1c2-0000-4000-8000-000000000001", "name": "삼성전자",
               "logoUrl": null, "brandColor": null, "initial": "삼",
               "ancestors": [{"id": "66850000-0000-4000-8000-000000000002", "name": "삼성", "logoUrl": null,
                 "brandColor": null, "initial": "삼"}], "verified": true},
             "job": {"id": "c2417b0e-0000-4000-8000-00000000000b", "name": "프로덕트 디자인", "ancestors": []},
             "rank": {"id": "e4a20000-0000-4000-8000-000000000005", "name": "책임", "ancestors": []}}],
           "desiredJobs": [{"id": "fb6b0000-0000-4000-8000-000000000007", "name": "PM", "ancestors": []}],
           "jobSeeking": true, "realName": "정하린",
           "participatingActivities": [{"activity": {"id": "86d00000-0000-4000-8000-00000000000a",
             "programId": "79c6", "name": "1일차", "program": {"id": "79c6", "name": "테크 컨퍼런스 2026"}},
             "selfRecorded": true, "completion": null}],
           "pastActivities": [{"activity": {"id": "86d00000-0000-4000-8000-00000000000c", "programId": "79c7",
             "name": "14기", "program": {"id": "79c7", "name": "SW 마에스트로"}}, "selfRecorded": false,
             "completion": {"completedAt": "2026-11-16T16:03:37.75Z", "recordedBy": "HOST"}},
             {"activity": null, "selfRecorded": true, "completion": {"completedAt": "2026-11-16T16:03:37.75Z", "recordedBy": "SELF"},
              "kind": "PERSONAL", "personal": {"id": "pr-9", "name": "코드잇 해커톤 2024", "organization": null,
                "organizationName": "코드잇", "kind": "HACKATHON", "from": "2024-03", "to": "2024-04", "url": null,
                "completed": true, "requestStatus": "PENDING", "reason": null}}],
           "projects": [{"id": "c9a10000-0000-4000-8000-00000000000d", "name": "모아", "from": "2025-03",
             "to": null, "relatedApps": [], "gitHubRepositories": []}]}},
        {"id": "65793c1e-4643-4800-bb1e-f17f0b46e987", "metAt": "2026-10-02T11:00:00+09:00", "source": "QR",
         "activity": null, "memo": null,
         "profile": {"handle": "jiho", "name": "지호", "job": null, "bio": null, "socialLinks": [], "links": [],
           "contacts": [], "imageUrl": null, "employmentStatus": null, "currentJobs": [], "desiredJobs": [],
           "jobSeeking": false, "realName": null, "participatingActivities": [], "pastActivities": [],
           "projects": []}},
        {"id": "daff02f6-93c8-41e1-90ba-0b473d8064c5", "metAt": "2025-12-24T19:30:00+09:00", "source": "QR",
         "activity": {"id": "86d00000-0000-4000-8000-00000000000e", "programId": "79c8",
           "name": "겨울 정기 모임 네트워킹 세션", "program": {"id": "79c8", "name": "대학생 연합 IT 창업 동아리 연말 총회"}},
         "memo": "명함만 받음",
         "profile": {"handle": "very.long.handle_2026", "name": "아주아주긴닉네임을쓰는사람의이름입니다서른자까지",
           "job": null, "bio": null, "socialLinks": [], "links": [], "contacts": [], "imageUrl": null,
           "employmentStatus": "STUDENT", "currentJobs": [], "desiredJobs": [], "jobSeeking": false,
           "realName": "남궁민수", "participatingActivities": [], "pastActivities": [], "projects": []}}]}
      """
    /// 발견 목록의 줄(모집 중 3 · 모집 예정 7), 분야, 조직. 서버 discover.md의 응답 모양이다
    static let discoverLines = #"""
      {"items": [{"id": "ac000000-0000-4000-8000-000000000001", "programId": "b0000000-0000-4000-8000-000000000001", "name": "개발 부트캠프 14기", "recruitment": {"from": {"date": "2026-11-01", "time": null}, "to": {"date": "2026-11-19", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": {"name": "강남역 스터디룸", "address": null, "short": "서울 강남구", "lat": null, "lng": null}, "trackGroups": [], "recruitmentStatus": "OPEN", "program": {"id": "b0000000-0000-4000-8000-000000000001", "name": "개발 부트캠프", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 2, "upcoming": 1, "closed": 1}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false, "related": {"kind": "SERIES", "series": {"id": "b0000000-0000-4000-8000-000000000004", "name": "SW 마에스트로", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}, {"id": "f1000000-0000-4000-8000-000000000003", "name": "창업"}], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 5}}, "activity": {"id": "ac000000-0000-4000-8000-000000000004", "programId": "b0000000-0000-4000-8000-000000000004", "name": "SW 마에스트로 18기", "recruitment": {"from": {"date": "2026-11-20", "time": null}, "to": {"date": "2026-12-10", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000004", "name": "SW 마에스트로", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}, {"id": "f1000000-0000-4000-8000-000000000003", "name": "창업"}], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 5}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": true}, "eligibility": "NONE", "sameHost": false}}, {"id": "ac000000-0000-4000-8000-000000000002", "programId": "b0000000-0000-4000-8000-000000000002", "name": "삼성휴먼테크논문대상 2027", "recruitment": {"from": {"date": "2026-10-20", "time": null}, "to": {"date": "2026-11-24", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "OPEN", "program": {"id": "b0000000-0000-4000-8000-000000000002", "name": "삼성휴먼테크논문대상", "kind": "CONTEST", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000005", "name": "공모전"}, {"id": "f1000000-0000-4000-8000-000000000004", "name": "AI"}], "organization": {"id": "0a000000-0000-4000-8000-000000000001", "name": "삼성전자", "logoUrl": null, "brandColor": "#1428A0", "initial": "삼", "ancestors": []}, "activityCounts": {"open": 1, "upcoming": 0, "closed": 3}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, {"id": "ac000000-0000-4000-8000-000000000003", "programId": "b0000000-0000-4000-8000-000000000003", "name": "Apple Developer Academy 2027 기수", "recruitment": {"from": {"date": "2026-11-10", "time": null}, "to": {"date": "2026-12-09", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "OPEN", "program": {"id": "b0000000-0000-4000-8000-000000000003", "name": "Apple Developer Academy", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}, {"id": "f1000000-0000-4000-8000-000000000002", "name": "디자인"}], "organization": {"id": "0a000000-0000-4000-8000-000000000003", "name": "APPLE", "logoUrl": null, "brandColor": "#007F80", "initial": "A", "ancestors": []}, "activityCounts": {"open": 1, "upcoming": 0, "closed": 2}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, {"id": "ac000000-0000-4000-8000-000000000004", "programId": "b0000000-0000-4000-8000-000000000004", "name": "SW 마에스트로 18기", "recruitment": {"from": {"date": "2026-11-20", "time": null}, "to": {"date": "2026-12-10", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000004", "name": "SW 마에스트로", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}, {"id": "f1000000-0000-4000-8000-000000000003", "name": "창업"}], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 5}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": true}, {"id": "ac000000-0000-4000-8000-000000000005", "programId": "b0000000-0000-4000-8000-000000000005", "name": "테크 컨퍼런스 2026 겨울", "recruitment": {"from": {"date": "2026-11-20", "time": null}, "to": {"date": "2026-12-01", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": {"name": "강남역 스터디룸", "address": null, "short": "서울 강남구", "lat": null, "lng": null}, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000005", "name": "테크 컨퍼런스", "kind": "CONFERENCE", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}, {"id": "f1000000-0000-4000-8000-000000000004", "name": "AI"}], "organization": {"id": "0a000000-0000-4000-8000-000000000001", "name": "삼성전자", "logoUrl": null, "brandColor": "#1428A0", "initial": "삼", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 2, "closed": 1}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, {"id": "ac000000-0000-4000-8000-000000000006", "programId": "b0000000-0000-4000-8000-000000000006", "name": "겨울 정기 모집: 아주 긴 이름의 회차가 두 줄을 넘어가는 경우를 본다", "recruitment": {"from": {"date": "2026-12-01", "time": null}, "to": null}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000006", "name": "대학생 연합 IT 창업 동아리 겨울 정기 모집 프로그램", "kind": "CLUB", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000003", "name": "창업"}], "organization": {"id": "0a000000-0000-4000-8000-000000000004", "name": "대학생 연합 IT 창업 동아리", "logoUrl": null, "brandColor": null, "initial": "대", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 0}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, {"id": "ac000000-0000-4000-8000-000000000007", "programId": "b0000000-0000-4000-8000-000000000007", "name": "디자인 스프린트 캠프 3기", "recruitment": {"from": {"date": "2026-12-15", "time": null}, "to": {"date": "2026-12-31", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000007", "name": "디자인 스프린트 캠프", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000002", "name": "디자인"}], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 0}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, {"id": "ac000000-0000-4000-8000-000000000008", "programId": "b0000000-0000-4000-8000-000000000008", "name": "AI 해커톤 2027", "recruitment": {"from": {"date": "2027-01-05", "time": null}, "to": {"date": "2027-01-20", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000008", "name": "AI 해커톤", "kind": "HACKATHON", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000004", "name": "AI"}, {"id": "f1000000-0000-4000-8000-000000000001", "name": "개발"}], "organization": {"id": "0a000000-0000-4000-8000-000000000001", "name": "삼성전자", "logoUrl": null, "brandColor": "#1428A0", "initial": "삼", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 2}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, {"id": "ac000000-0000-4000-8000-000000000009", "programId": "b0000000-0000-4000-8000-000000000009", "name": "창업 경진대회 2027", "recruitment": {"from": {"date": "2027-01-12", "time": null}, "to": {"date": "2027-02-01", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000009", "name": "창업 경진대회", "kind": "CONTEST", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000003", "name": "창업"}, {"id": "f1000000-0000-4000-8000-000000000005", "name": "공모전"}], "organization": {"id": "0a000000-0000-4000-8000-000000000004", "name": "대학생 연합 IT 창업 동아리", "logoUrl": null, "brandColor": null, "initial": "대", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 1}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}, {"id": "ac000000-0000-4000-8000-000000000010", "programId": "b0000000-0000-4000-8000-000000000010", "name": "프로덕트 디자인 스쿨 2기", "recruitment": {"from": {"date": "2027-02-01", "time": null}, "to": {"date": "2027-02-20", "time": "17:00"}}, "period": {"from": null, "to": null}, "place": null, "trackGroups": [], "recruitmentStatus": "UPCOMING", "program": {"id": "b0000000-0000-4000-8000-000000000010", "name": "프로덕트 디자인 스쿨", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [{"id": "f1000000-0000-4000-8000-000000000002", "name": "디자인"}], "organization": {"id": "0a000000-0000-4000-8000-000000000003", "name": "APPLE", "logoUrl": null, "brandColor": "#007F80", "initial": "A", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 0}}, "joinMode": "EXTERNAL", "capacity": null, "closedAt": null, "recruitmentAlert": false}], "nextCursor": null, "totalCount": 10}
      """#

    static let discoverFields = #"""
      {"items": [{"id": "f1000000-0000-4000-8000-000000000001", "name": "개발", "programCount": 5}, {"id": "f1000000-0000-4000-8000-000000000004", "name": "AI", "programCount": 3}, {"id": "f1000000-0000-4000-8000-000000000002", "name": "디자인", "programCount": 3}, {"id": "f1000000-0000-4000-8000-000000000003", "name": "창업", "programCount": 3}, {"id": "f1000000-0000-4000-8000-000000000005", "name": "공모전", "programCount": 2}], "totalCount": 5}
      """#

    static let discoverOrganizations = #"""
      {"items": [{"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "kind": null, "homepageDomain": null, "ancestorNames": [], "autoIconUrl": null, "region": null, "activityCount": 5, "programCount": 3}, {"id": "0a000000-0000-4000-8000-000000000001", "name": "삼성전자", "logoUrl": null, "brandColor": "#1428A0", "initial": "삼", "kind": null, "homepageDomain": null, "ancestorNames": [], "autoIconUrl": null, "region": null, "activityCount": 4, "programCount": 3}, {"id": "0a000000-0000-4000-8000-000000000003", "name": "APPLE", "logoUrl": null, "brandColor": "#007F80", "initial": "A", "kind": null, "homepageDomain": null, "ancestorNames": [], "autoIconUrl": null, "region": null, "activityCount": 2, "programCount": 2}, {"id": "0a000000-0000-4000-8000-000000000004", "name": "대학생 연합 IT 창업 동아리", "logoUrl": null, "brandColor": null, "initial": "대", "kind": null, "homepageDomain": null, "ancestorNames": [], "autoIconUrl": null, "region": null, "activityCount": 2, "programCount": 2}, {"id": "0a000000-0000-4000-8000-000000000010", "name": "서울대학교 컴퓨터공학부", "logoUrl": null, "brandColor": null, "initial": "서", "kind": null, "homepageDomain": null, "ancestorNames": [], "autoIconUrl": null, "region": null, "activityCount": 1, "programCount": 1}, {"id": "0a000000-0000-4000-8000-000000000011", "name": "카카오", "logoUrl": null, "brandColor": null, "initial": "카", "kind": null, "homepageDomain": null, "ancestorNames": [], "autoIconUrl": null, "region": null, "activityCount": 1, "programCount": 1}, {"id": "0a000000-0000-4000-8000-000000000012", "name": "네이버 커넥트재단", "logoUrl": null, "brandColor": null, "initial": "네", "kind": null, "homepageDomain": null, "ancestorNames": [], "autoIconUrl": null, "region": null, "activityCount": 1, "programCount": 1}], "totalCount": 7}
      """#

    /// 지역 목록(서버 region-field.md "지역 목록의 활동 수")
    static let regions = #"""
      {"items": [
        {"code": "서울", "programCount": 4, "activityCount": 9, "cities": [
          {"code": "서울 강남구", "name": "강남구", "activityCount": 5}, {"code": "서울 관악구", "name": "관악구", "activityCount": 3}]},
        {"code": "경기", "programCount": 3, "activityCount": 6, "cities": [
          {"code": "경기 성남시", "name": "성남시", "activityCount": 4}, {"code": "경기 수원시", "name": "수원시", "activityCount": 2}]},
        {"code": "부산", "programCount": 1, "activityCount": 2, "cities": []},
        {"code": "세종", "programCount": 1, "activityCount": 1, "cities": []},
        {"code": "제주", "programCount": 0, "activityCount": 0, "cities": []}],
       "online": {"code": "온라인", "activityCount": 3}, "totalCount": 5}
      """#
  }
#endif
