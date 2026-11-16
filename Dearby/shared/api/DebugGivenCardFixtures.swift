#if DEBUG
  /// 건넨 명함 목록의 가짜 응답(서버 card-exchange.md "건넨 명함"의 예시 모양): 회원 · 거둔 기록 · 게스트
  extension DebugFixtures {
    static let givenCards = """
      {"items": [
        {"id": "3d06a2bf-7862-4ed9-9901-0162a95e4559", "receiver": {"handle": "harin", "name": "하린", "imageUrl": null},
         "guest": false, "cardId": "7c64f073-3891-4c6b-9ffe-50173c90fcc7", "metAt": "2026-11-16T16:18:02.118273+09:00",
         "source": "QR", "activity": {"id": "86d00000-0000-4000-8000-00000000000a", "name": "1일차",
           "program": {"id": "79c6", "name": "테크 컨퍼런스 2026"}},
         "givenAt": "2026-11-16T17:26:23.946204+09:00"},
        {"id": "9e78474f-fc93-4af7-bf8f-63182a2b9670", "receiver": null, "guest": true,
         "cardId": "ada9188d-d5ea-4234-b5b3-1b3580083005", "metAt": "2026-11-15T12:00:00+09:00", "source": "QR",
         "activity": null, "givenAt": "2026-11-15T12:00:00+09:00"},
        {"id": "50a0779a-3154-4eca-99b2-d0e344fde24f", "receiver": {"handle": "jiho", "name": "지호", "imageUrl": null},
         "guest": false, "cardId": null, "metAt": "2026-10-02T11:00:00+09:00", "source": "QR", "activity": null,
         "givenAt": "2026-10-02T11:00:00+09:00"}]}
      """
  }
#endif
