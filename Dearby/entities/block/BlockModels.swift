import Foundation

// 회원 차단(서버 block.md). 핸들로 가리키고, 차단은 상대에게 알리지 않는다

/// 내가 차단한 사람 한 명(`GET /v1/blocks/me`의 항목, `PUT /v1/blocks/{handle}`의 응답).
/// `name`은 닉네임(비면 서버가 핸들을 넣는다), `blockedAt`은 처음 차단한 시각이다
nonisolated struct BlockedUser: Decodable, Hashable, Identifiable, Sendable {
  let handle: String
  let name: String
  let imageUrl: String?
  let blockedAt: Date

  var id: String { handle }
}

/// 내 차단 목록. 최근에 차단한 순이고 쪽은 없다(탈퇴한 사람은 빠진다)
nonisolated struct BlockedUserList: Decodable, Sendable {
  let items: [BlockedUser]
}

/// 차단할 사람(메뉴에서 고른 뒤 확인을 묻는 동안 든다)
struct BlockTarget: Identifiable, Hashable {
  let handle: String
  let name: String
  /// 신고를 보낸 뒤 이어서 묻는 차단이다("○○님도 차단할까요")
  var followsReport = false
  /// 사람이 아니라 그 사람이 보낸 팀 초대 · 합류 요청의 메시지를 신고한다(서버 report.md "팀 초대").
  /// 핸들을 모르는 보낸 사람이면 `handle`이 비고, 신고 뒤 차단은 묻지 않는다
  var message: ReportedMessage?

  var id: String { message?.invitationID ?? handle }
}

/// 신고할 팀 초대 · 합류 요청 메시지
struct ReportedMessage: Hashable {
  let invitationID: String
  let isJoinRequest: Bool
}

/// 차단 · 풀기와 차단 때문에 막힌 요청의 문구(서버 block.md "차단하면")
nonisolated enum BlockText {
  /// 차단하기 확인에서 무엇이 바뀌는지(웹 docs/flows/cards.md "신고와 차단"과 같은 글. 계약 02 "차단한 상대와는 교환되지 않습니다" ·
  /// "신고 · 차단한 상대에게는 내 카드가 보이지 않습니다", 서버 "상대에게 알리지 않는다")
  static let confirmMessage =
    "서로 명함을 주고받을 수 없고, 참가자 목록에서 서로 보이지 않아요. 상대에게는 알리지 않아요.\n설정 › 차단한 사람에서 언제든 풀 수 있어요"

  static func confirmTitle(_ target: BlockTarget) -> String {
    target.followsReport ? "\(target.name)님도 차단할까요" : "\(target.name)님을 차단할까요"
  }

  static func confirmMessage(_ target: BlockTarget) -> String {
    target.followsReport ? "신고와 차단은 따로예요. 차단하면 \(confirmMessage)" : confirmMessage
  }

  /// 내가 차단한 사람의 QR을 찍었다(409 `USER_BLOCKED`)
  static let scanBlocked = "차단한 사람과는 명함을 주고받을 수 없어요. 설정 › 차단한 사람에서 풀 수 있어요"

  /// 내가 차단한 사람에게 명함을 주려 했다(409 `USER_BLOCKED`: 나도 명함 주기 · 목록에서 건네기)
  static let giveBlocked = scanBlocked
}
