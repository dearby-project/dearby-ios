import Foundation

/// 소속 화면의 글
nonisolated enum AffiliationLabels {
  /// 기한: `2027년 11월 17일 (수)까지`(올해면 연도 없이), 지났으면 `기한이 지났어요`
  static func expiryText(_ affiliation: Affiliation, now: Date = .now) -> String {
    if affiliation.expired { return "기한이 지났어요" }
    let today = CalendarDay.today(now: now)
    return "\(CalendarDay.today(now: affiliation.expiresAt).text(.parenthesized, today: today))까지"
  }

  /// 소속 줄의 아랫줄: 도메인 · 기한
  static func detail(_ affiliation: Affiliation, now: Date = .now) -> String {
    if affiliation.expired { return "\(affiliation.emailDomain) · 다시 인증하면 이어져요" }
    return "\(affiliation.emailDomain) · \(expiryText(affiliation, now: now))"
  }

  /// 기한이 30일 안으로 남았는지(다시 인증을 권한다)
  static func expiresSoon(_ affiliation: Affiliation, now: Date = .now) -> Bool {
    !affiliation.expired && affiliation.expiresAt.timeIntervalSince(now) < 30 * 24 * 3600
  }

  /// 동아리 등록 요청의 상태 글
  static func statusText(_ request: ClubRequest) -> String {
    switch request.status {
    case .pending: "확인하고 있어요"
    case .approved: "등록됐어요"
    case .rejected: "등록하지 않았어요"
    case .unknown: "확인하고 있어요"
    }
  }
}
