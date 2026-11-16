import Foundation

// 소속과 동아리 등록 요청의 응답 모델(서버 affiliation.md, 계약 02 "조직"의 "소속" · "동아리")

/// 기관 이메일로 인증한 소속. 회원과 조직마다 하나이고 1년 뒤 기한이 지나면 `expired`가 true다(지우지 않는다. 다시 인증하면 이어진다)
nonisolated struct Affiliation: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  /// 최하위 조직. `ancestorNames`가 실려 온다(`테스트대학교 › 컴퓨터공학과`)
  let organization: OrganizationSummary
  /// 인증한 주소의 도메인(주소는 저장하지 않는다)
  let emailDomain: String
  let verifiedAt: Date
  let expiresAt: Date
  let expired: Bool
}

/// 동아리 소속: 그 동아리 프로그램에 참가 중이거나 수료한 기록마다 하나(인증 대신 참가 기록, 기한 없음)
nonisolated struct ClubAffiliation: Decodable, Hashable, Sendable {
  /// 회차의 몇 칸만(프로필의 "○○ 동아리 26기")
  nonisolated struct Activity: Decodable, Hashable, Sendable {
    let id: String
    let name: String
  }

  let organization: OrganizationSummary
  let activity: Activity
  /// 수집한 활동의 본인 기록으로 생긴 소속(화면은 "본인이 기록함")
  let selfRecorded: Bool
}

/// `GET /v1/affiliations/me`
nonisolated struct MyAffiliations: Decodable, Hashable, Sendable {
  let verified: [Affiliation]
  let clubs: [ClubAffiliation]
}

/// `POST /v1/affiliations` 본문. `idToken`은 Firebase 이메일 링크 로그인의 ID 토큰
nonisolated struct AffiliationBody: Encodable, Sendable {
  let organizationId: String
  let idToken: String
}

/// 동아리 등록 요청 하나. 운영자가 확인해 만든다(승인되면 `organizationId`에 그 동아리)
nonisolated struct ClubRequest: Decodable, Hashable, Identifiable, Sendable {
  enum Status: String, Decodable, Sendable {
    case pending = "PENDING"
    case approved = "APPROVED"
    case rejected = "REJECTED"
    case unknown

    init(from decoder: any Decoder) throws {
      self = Status(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .unknown
    }
  }

  let id: String
  let name: String
  let description: String?
  let officialUrl: String
  let parentOrganizationId: String?
  let status: Status
  let organizationId: String?
  /// 거절한 까닭
  let reason: String?
  let createdAt: Date
  let decidedAt: Date?
}

nonisolated struct ClubRequestList: Decodable, Sendable {
  let items: [ClubRequest]
}

/// `POST /v1/club-requests` 본문: 이름(100자) · 소개(1000자, 선택) · 공식 링크(https 500자) · 교내 동아리면 대학
nonisolated struct ClubRequestBody: Encodable, Sendable {
  let name: String
  let description: String?
  let officialUrl: String
  let parentOrganizationId: String?
}
