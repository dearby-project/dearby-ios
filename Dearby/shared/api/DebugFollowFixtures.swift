#if DEBUG
  /// 조직 · 시리즈 팔로우의 가짜 응답(서버 follow.md의 예시 모양). `DEARBY_FIXTURE_FOLLOW=on`이면 조직 · 시리즈 화면이 팔로우한 모습,
  /// `anon`이면 로그아웃 상태(`following`이 null)로 읽은 모습이고 그 밖에는 팔로우하지 않은 모습이다.
  /// `DEARBY_FIXTURE_FOLLOWS=empty`면 설정 › 팔로우한 곳이 빈다
  extension DebugFixtures {
    /// 조직 화면(`GET /v1/organizations/{id}`): 어떤 id로 열어도 삼성전자 모양에 그 id를 붙인다
    static func organization(path: String) -> Organization? {
      let prefix = "/v1/organizations/"
      guard path.hasPrefix(prefix), !path.dropFirst(prefix.count).contains("/") else { return nil }
      let id = String(path.dropFirst(prefix.count))
      var organization = decode(
        """
        {"id": "\(id)", "name": "삼성전자", "logoUrl": null, "brandColor": "#1428A0", "initial": "삼",
         "ancestors": [{"id": "0a000000-0000-4000-8000-000000000020", "name": "삼성", "logoUrl": null,
           "brandColor": "#1428A0", "initial": "삼"}], "kind": "COMPANY"}
        """, as: Organization.self)
      applyFollow(count: 1284, to: &organization.followerCount, following: &organization.following)
      return organization
    }

    /// 프로그램 화면에 팔로워 수와 내 팔로우 상태를 얹는다
    static func withFollow(_ program: Program) -> Program {
      var program = program
      applyFollow(count: 342, to: &program.followerCount, following: &program.following)
      return program
    }

    private static func applyFollow(
      count: Int, to followerCount: inout Int?, following: inout Bool?
    ) {
      switch value("FOLLOW") {
      case "on":
        followerCount = count
        following = true
      case "anon":
        followerCount = count
        following = nil
      default:
        followerCount = count
        following = false
      }
    }

    /// `GET /v1/follows/me`
    static var myFollows: String {
      if value("FOLLOWS") == "empty" { return #"{"organizations": [], "programs": []}"# }
      return #"""
        {"organizations": [
          {"organization": {"id": "0a000000-0000-4000-8000-000000000001", "name": "삼성전자", "logoUrl": null, "brandColor": "#1428A0", "initial": "삼", "ancestorNames": ["삼성"], "region": "경기 수원시"},
           "followedAt": "2026-11-17T14:51:46+09:00"},
          {"organization": {"id": "0a000000-0000-4000-8000-000000000004", "name": "대학생 연합 IT 창업 동아리", "logoUrl": null, "brandColor": null, "initial": "대", "ancestorNames": [], "region": null},
           "followedAt": "2026-11-10T09:00:00+09:00"}],
         "programs": [
          {"program": {"id": "b0000000-0000-4000-8000-000000000004", "name": "SW 마에스트로", "kind": "BOOTCAMP", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [], "organization": {"id": "0a000000-0000-4000-8000-000000000002", "name": "가나 재단", "logoUrl": null, "brandColor": null, "initial": "가", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 5}},
           "followedAt": "2026-11-16T20:00:00+09:00"},
          {"program": {"id": "b0000000-0000-4000-8000-000000000006", "name": "대학생 연합 IT 창업 동아리 겨울 정기 모집 프로그램", "kind": "CLUB", "mode": "PROGRAM", "description": null, "brandColor": null, "cover": null, "logo": null, "websiteUrl": null, "tags": [], "organization": {"id": "0a000000-0000-4000-8000-000000000004", "name": "대학생 연합 IT 창업 동아리", "logoUrl": null, "brandColor": null, "initial": "대", "ancestors": []}, "activityCounts": {"open": 0, "upcoming": 1, "closed": 0}},
           "followedAt": "2026-11-01T09:00:00+09:00"}]}
        """#
    }
  }
#endif
