import Foundation

/// 맞춤 대기열의 프로그램 한 장(웹 `QueueProgram`, 시안 ㉒). 서버에 대기열 API가 없어 예시 값(`QueueSamples`)으로만 움직인다
nonisolated struct QueueProgram: Hashable, Identifiable, Sendable {
  /// 카드 태그 칩 하나: 아이콘은 SF Symbol 이름이고 `label`이 있으면 굵게 앞에 붙인다
  struct Tag: Hashable, Sendable {
    let systemImage: String
    var label: String?
    let text: String
  }

  /// 추천 이유 칩(둘까지): 팔로우 근거는 반짝이, 비슷한 프로그램은 하트
  struct Reason: Hashable, Sendable {
    enum Kind: Sendable { case follow, similar }
    let kind: Kind
    let text: String
  }

  /// 프로그램 화면의 "모집 중" 행으로 싣는 예시 활동. 서버에 없는 활동이라 행은 누를 수 없다(대기열이 서버로 바뀔 때까지 알려진 한계)
  struct OpenActivity: Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let hostLine: String
    /// 모집 줄(날짜 소제목이 없는 목록이라 날짜까지 쓴다)
    let recruitment: String
    var place: String?
  }

  let id: String
  /// 서버 프로그램 종류(`BOOTCAMP` 등)
  let kind: String
  let title: String
  let organization: String
  /// 에셋 이름(`Queue/Logo13`)
  var logo: String?
  /// 전면 커버 에셋 이름(`Queue/Cover13`). 없으면 브랜드 색 바탕 위에 흰 상자의 로고(웹 sample과 같은 짝)
  var cover: String?
  /// 커버가 없을 때의 바탕 색(`#RRGGBB`)
  let color: String
  var tags: [Tag] = []
  let reasons: [Reason]
  /// 카드의 마감 캡슐 글. 서버가 줄 값이라 예시는 만든 글을 그대로 둔다(모집 예정은 "D-55"처럼 마감 없이)
  var deadlineText: String?
  /// 프로그램 화면의 분야 칩
  var fields: [String] = []
  var desc = ""
  /// 모집 중 · 모집 예정 · 지난 활동 개수
  var counts: [Int] = [0, 0, 0]
  var openActivities: [OpenActivity] = []
}
