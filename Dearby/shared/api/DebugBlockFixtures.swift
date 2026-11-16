#if DEBUG
  /// 차단 목록의 가짜 응답(서버 block.md의 예시 모양). `DEARBY_FIXTURE_BLOCKS=empty`면 빈 목록
  extension DebugFixtures {
    static var blocks: String {
      if value("BLOCKS") == "empty" { return #"{"items": [], "totalCount": 0}"# }
      return """
        {"items": [
          {"handle": "user_4", "name": "넷", "imageUrl": null, "blockedAt": "2026-11-17T03:40:12.12Z"},
          {"handle": "minseo_k", "name": "민서", "imageUrl": null, "blockedAt": "2026-10-02T11:00:00Z"}],
         "totalCount": 2}
        """
    }
  }
#endif
