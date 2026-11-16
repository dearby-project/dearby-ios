#if DEBUG
  /// 소속 · 동아리 등록 요청 · 조직에 등록된 활동의 가짜 응답(서버 affiliation.md의 예시 모양).
  /// `DEARBY_FIXTURE_AFFILIATION=add|club`이면 소속 화면이 열리자마자 소속 추가 · 동아리 요청 시트를 연다.
  /// 소속 추가는 메일을 보낸 척하고, 붙여 넣은 링크의 `oobCode`가 `expired`면 만료, 아니면 인증된다
  extension DebugFixtures {
    static let affiliations = """
      {"verified": [
        {"id": "f3c60000-0000-4000-8000-000000000001",
         "organization": {"id": "0d250000-0000-4000-8000-000000000001", "name": "컴퓨터공학과", "logoUrl": null,
           "brandColor": null, "initial": "컴", "ancestorNames": ["테스트대학교"], "region": null},
         "emailDomain": "testuniv.ac.kr", "verifiedAt": "2026-11-17T02:09:03Z",
         "expiresAt": "2027-11-17T02:09:03Z", "expired": false},
        {"id": "f3c60000-0000-4000-8000-000000000002",
         "organization": {"id": "0d250000-0000-4000-8000-000000000002", "name": "디어바이", "logoUrl": null,
           "brandColor": null, "initial": "디", "ancestorNames": [], "region": "서울 강남구"},
         "emailDomain": "dearby.kr", "verifiedAt": "2025-10-01T02:09:03Z",
         "expiresAt": "2026-10-01T02:09:03Z", "expired": true}],
       "clubs": [
        {"organization": {"id": "0d250000-0000-4000-8000-000000000003", "name": "넥스터즈", "logoUrl": null,
           "brandColor": null, "initial": "넥", "ancestorNames": [], "region": null},
         "activity": {"id": "ac000000-0000-4000-8000-000000000009", "name": "넥스터즈 26기"},
         "selfRecorded": true}]}
      """

    /// 조직에 등록된 프로그램(가짜 활동 줄의 앞 두 프로그램)
    static var registeredPrograms: [Program] {
      decode(discoverLines, as: ActivityPage.self).items.prefix(2).map(\.program)
    }

    static let clubRequests = """
      {"items": [
        {"id": "c1000000-0000-4000-8000-000000000001", "name": "테스트대 iOS 스터디", "description": null,
         "officialUrl": "https://instagram.com/test-ios", "parentOrganizationId": "0d250000-0000-4000-8000-000000000004",
         "status": "PENDING", "organizationId": null, "reason": null,
         "createdAt": "2026-11-17T03:00:00Z", "decidedAt": null},
        {"id": "c1000000-0000-4000-8000-000000000002", "name": "코드 산책", "description": "주말 알고리즘 모임",
         "officialUrl": "https://example.com", "parentOrganizationId": null,
         "status": "REJECTED", "organizationId": null, "reason": "이미 등록된 동아리와 같아요",
         "createdAt": "2026-11-10T03:00:00Z", "decidedAt": "2026-11-12T03:00:00Z"}]}
      """
  }
#endif
