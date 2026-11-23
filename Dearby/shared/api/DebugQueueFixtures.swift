#if DEBUG
  import Foundation

  /// 맞춤 대기열의 가짜 응답(서버 recommendation.md의 예시 모양). 예전의 예시 데이터를 대신한다.
  /// `DEARBY_FIXTURE_QUEUE`: 안 주면 오늘 묶음 일곱 장(아직 아무 반응도 없어 진입 화면이 먼저), `seen3`(앞 세 장을 본 모습), `empty`(오늘 고른 활동 없음),
  /// `fail`(받지 못함), `none`(다음 묶음이 늘 그대로). `DEARBY_FIXTURE_QUEUEFAIL=1`이면 신호를 보내지 못한 것으로 친다.
  /// 다음 묶음은 처음엔 새 카드 셋을 붙이고, 그다음엔 앞 카드 셋을 `seen: false`로 뒤에 다시 넣는다(서버 "다음 묶음"과 같은 모양)
  extension MatchQueueModel {
    func fixtureBundle(refill: Bool) throws -> QueueBundle {
      let mode = DebugFixtures.value("QUEUE")
      if mode == "fail", !refill { throw APIError.invalidResponse }
      if mode == "empty", !refill {
        return QueueBundle(date: Self.fixtureDate, items: [], personalized: true)
      }
      guard refill else {
        let items = Self.fixtureItems(0..<7).enumerated().map { index, item in
          var item = item
          item.seen = mode == "seen3" && index < 3
          return item
        }
        return QueueBundle(date: Self.fixtureDate, items: items, personalized: true)
      }
      fixtureRefills += 1
      var next = items
      if mode == "none" {
        // 그대로
      } else if fixtureRefills == 1 {
        next += Self.fixtureItems(7..<10)
      } else {
        let again = next.prefix(3).map { item -> QueueItem in
          var item = item
          item.seen = false
          return item
        }
        next = Array(next.dropFirst(3)) + again
      }
      return QueueBundle(date: Self.fixtureDate, items: next, personalized: true)
    }

    private static let fixtureDate = "2026-11-17"

    private static func fixtureItems(_ range: Range<Int>) -> [QueueItem] {
      let json = "[" + range.map { fixtureJSON($0) }.joined(separator: ",") + "]"
      return DebugFixtures.decode(json, as: [QueueItem].self)
    }

    /// 가짜 카드: 카드 하나가 시리즈 하나다(시리즈는 모두 다르다). 기수 수 `count`는 1 · 2 · 3을 섞었고,
    /// 대표 활동 이름이 "시리즈명 n기" 꼴인 것과 아닌 것(소프티어: 시리즈 이름과 다르게 시작, 삼성 AI 포럼: 시리즈 이름과 같게 시작)이 들어 있다
    static func fixtureJSON(_ n: Int) -> String {
      let rows:
        [(
          program: Int, name: String, series: String, kind: String, org: String, color: String,
          due: String, place: String?, reasons: [String], tags: [(String, String)],
          bookmarked: Bool, count: Int
        )] = [
          (
            1, "카카오테크 부트캠프 5기", "카카오테크 부트캠프", "BOOTCAMP", "카카오", "#F7D800", "2026-11-18", "성남 분당구",
            ["찜한 'Spring 백엔드 스터디'와 비슷해요", "클라우드", "11월 18일 마감"], [("1", "클라우드"), ("2", "백엔드")],
            false, 3
          ),
          (
            2, "크래프톤 정글 11기", "크래프톤 정글", "BOOTCAMP", "크래프톤", "#14171C", "2026-11-29", nil,
            ["희망 직무 '백엔드 개발자'와 맞아요", "부트캠프"], [("2", "백엔드")], true, 2
          ),
          (
            10, "우아한테크코스 7기", "우아한테크코스", "BOOTCAMP", "우아한형제들", "#2AC1BC", "2026-12-20", nil,
            ["내 소속 삼성"], [("2", "백엔드")], false, 1
          ),
          (
            3, "SSAFY 17기", "SSAFY", "BOOTCAMP", "삼성", "#1428A0", "2026-11-23", "캠퍼스별로 달라요",
            ["팔로우한 삼성", "데이터·AI", "11월 23일 마감"], [("3", "데이터·AI"), ("4", "웹·앱")], false, 3
          ),
          (
            4, "삼성 AI 포럼 2026", "삼성 AI 포럼", "CONFERENCE", "삼성전자", "#1428A0", "2026-11-30", "서울 서초구",
            ["팔로우한 삼성전자"], [("3", "데이터·AI")], false, 1
          ),
          (
            5, "소프티어 부트캠프 9기", "현대자동차그룹 소프티어 부트캠프", "BOOTCAMP", "현대자동차그룹", "#002C5F", "2026-11-19",
            "서울 강남구", ["지난 기수에 신청했어요", "11월 19일 마감"], [("1", "클라우드")], false, 2
          ),
          (
            6, "FLY AI Challenger 10기", "SKT FLY AI Challenger", "BOOTCAMP", "SK텔레콤", "#EAAB4A",
            "2026-11-26", "서울 관악구", ["같은 SK 그룹"], [("3", "데이터·AI")], false, 2
          ),
          (
            7, "SK AIGEN 1기", "AIGEN", "BOOTCAMP", "SK", "#D0102A", "2026-12-05", nil, ["데이터·AI"],
            [("3", "데이터·AI")], false, 1
          ),
          (
            8, "네이버 부스트캠프 10기", "네이버 부스트캠프", "BOOTCAMP", "네이버 커넥트재단", "#03C75A", "2026-12-08",
            "온라인", ["백엔드·Spring"], [("2", "백엔드")], false, 2
          ),
          (
            9, "LG 유플러스 유레카 6기", "LG 유플러스 유레카", "BOOTCAMP", "LG유플러스", "#E6007E", "2026-12-12",
            "서울 마곡", ["부트캠프"], [("4", "웹·앱")], false, 1
          ),
        ]
      let row = rows[n]
      let tags = row.tags.map {
        #"{"id": "f2000000-0000-4000-8000-00000000000\#($0.0)", "name": "\#($0.1)"}"#
      }
      .joined(separator: ",")
      let place =
        row.place.map {
          #"{"name": "\#($0)", "address": null, "short": "\#($0)", "lat": null, "lng": null}"#
        } ?? "null"
      let programID = "b2000000-0000-4000-8000-0000000000\(String(format: "%02d", row.program))"
      let program = #"""
        {"id": "\#(programID)", "name": "\#(row.series)", "kind": "\#(row.kind)", "mode": "PROGRAM", "description": null, "brandColor": "\#(row.color)", "cover": null, "logo": null, "websiteUrl": null, "tags": [\#(tags)], "organization": {"id": "0a000000-0000-4000-8000-000000000001", "name": "\#(row.org)", "logoUrl": null, "brandColor": "\#(row.color)", "initial": "\#(row.org.prefix(1))", "ancestors": []}, "activityCounts": {"open": 1, "upcoming": 0, "closed": 2}}
        """#
      let reasons = row.reasons.map { "\"\($0)\"" }.joined(separator: ",")
      return #"""
        {"activity": {"id": "ac200000-0000-4000-8000-0000000000\#(String(format: "%02d", n))", "programId": "\#(programID)", "name": "\#(row.name)", "recruitment": {"from": {"date": "\#(n == 7 ? "2026-12-01" : "2026-11-01")", "time": null}, "to": {"date": "\#(row.due)", "time": null}}, "period": {"from": {"date": "2027-01-04", "time": null}, "to": {"date": "2027-06-30", "time": null}}, "place": \#(place), "trackGroups": [], "recruitmentStatus": "\#(n == 7 ? "UPCOMING" : n == 8 ? "CLOSED" : "OPEN")", "program": \#(program)}, "program": \#(program), "activityCount": \#(row.count), "fields": [\#(tags)], "reasons": [\#(reasons)], "bookmarked": \#(row.bookmarked), "seen": false, "recruitmentAlert": false, "programFollowed": false}
        """#
    }
  }
#endif

#if DEBUG
  /// 찜한 활동의 가짜 응답: 첫 쪽 여섯 장 + 둘째 쪽 넷(`nextCursor`로 이어 받기). `DEARBY_FIXTURE_BOOKMARKS=empty`면 비고 `fail`이면 받지 못한다
  extension BookmarksStore {
    func fixturePage(cursor: String?) throws -> BookmarkedActivityPage {
      let mode = DebugFixtures.value("BOOKMARKS")
      if mode == "fail" { throw APIError.invalidResponse }
      if mode == "empty" {
        return DebugFixtures.decode(
          #"{"items": [], "nextCursor": null, "totalCount": 0}"#, as: BookmarkedActivityPage.self)
      }
      let range = cursor == nil ? 0..<6 : 6..<10
      let items = range.map { index -> String in
        MatchQueueModel.fixtureJSON(index).replacingOccurrences(
          of: "\"bookmarked\": ",
          with: "\"bookmarkedAt\": \"2026-11-17T0\(index % 9):12:45Z\", \"bookmarked\": ")
      }
      let next = cursor == nil ? #""p2""# : "null"
      return DebugFixtures.decode(
        #"{"items": [\#(items.joined(separator: ","))], "nextCursor": \#(next), "totalCount": 10}"#,
        as: BookmarkedActivityPage.self)
    }
  }
#endif
