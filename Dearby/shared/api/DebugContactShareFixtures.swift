#if DEBUG
  /// 참가자 목록의 가짜 응답(서버 contact-share.md의 예시 모양). `DEARBY_FIXTURE_SHARE`로 상태를 고른다:
  /// 주지 않으면 켠 상태, `off`(아직 켜지 않음 · 처음 들어가면 묻는다) · `closed` · `empty`(나만 켬) · `none`(호스트가 끔 · 줄 없음)
  extension DebugFixtures {
    /// 목록에 나 보이기(가짜 상태에서 켜고 끄면 바뀐다)
    nonisolated(unsafe) static var contactShareShown = value("SHARE") != "off"

    static func myContactShare() -> String {
      let share = value("SHARE")
      return """
        {"enabled": \(share != "none"), "participant": true, "shown": \(contactShareShown),
         "closesOn": "2027-01-17", "closed": \(share == "closed")}
        """
    }

    /// 받은 명함이 있는 사람(하린, 명함도 건넴) · 건네기 전인 사람 · 본인 기록 · 긴 이름
    static var contactList: String {
      if value("SHARE") == "empty" { return #"{"items": [], "totalCount": 0}"# }
      return """
        {"items": [
          {"handle": "harin", "name": "하린", "imageUrl": null, "selfRecorded": false,
           "givenCardId": "fixture-given-harin", "receivedCardId": "3d06a2bf-7862-4ed9-9901-0162a95e4559"},
          {"handle": "seojun", "name": "서준", "imageUrl": null, "selfRecorded": false,
           "givenCardId": null, "receivedCardId": null},
          {"handle": "yuna.k", "name": "유나", "imageUrl": null, "selfRecorded": true,
           "givenCardId": null, "receivedCardId": null},
          {"handle": "very.long.handle_2026", "name": "아주아주긴닉네임을쓰는사람의이름입니다서른자까지",
           "imageUrl": null, "selfRecorded": false, "givenCardId": null, "receivedCardId": null}],
         "totalCount": 4}
        """
    }

    /// 목록 줄의 공개 프로필 요약(`GET /v1/profiles/{handle}`). 없는 핸들은 요약 없이 그린다
    static func publicProfile(handle: String) -> String? {
      switch handle {
      case "seojun":
        return """
          {"handle": "seojun", "name": "서준", "employmentStatus": "STUDENT", "currentJobs": [],
           "desiredJobs": [], "jobSeeking": false, "bio": "백엔드와 데이터 파이프라인을 공부해요.",
           "socialLinks": [], "links": [], "contacts": [], "imageUrl": null}
          """
      case "harin":
        return """
          {"handle": "harin", "name": "하린", "employmentStatus": "EMPLOYED", "currentJobs": [
            {"organization": {"id": "0858a1c2-0000-4000-8000-000000000001", "name": "삼성전자", "logoUrl": null,
              "brandColor": null, "initial": "삼", "ancestors": [], "verified": true},
             "job": {"id": "c2417b0e-0000-4000-8000-00000000000b", "name": "프로덕트 디자인", "ancestors": []},
             "rank": null}],
           "desiredJobs": [], "jobSeeking": false, "bio": "제품을 만드는 디자이너예요.",
           "socialLinks": [], "links": [], "contacts": [], "imageUrl": null}
          """
      default:
        return nil
      }
    }
  }
#endif
