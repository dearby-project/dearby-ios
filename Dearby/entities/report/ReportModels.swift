import Foundation

// 프로필 신고(서버 report.md `POST /v1/reports/profiles`)와 팀 초대 메시지 신고(`POST /v1/reports/team-invitations`). 신고와 차단은 따로다: 신고해도 차단되지 않는다(서버 block.md)

/// 신고하는 까닭(웹 docs/flows/cards.md "신고와 차단"과 같은 글)
nonisolated enum ReportReason: String, CaseIterable, Identifiable, Sendable {
  case impersonation = "IMPERSONATION"
  case spam = "SPAM"
  case inappropriate = "INAPPROPRIATE"
  case other = "OTHER"

  var id: String { rawValue }

  var label: String {
    switch self {
    case .impersonation: "나나 다른 사람을 사칭해요"
    case .spam: "스팸이나 광고예요"
    case .inappropriate: "부적절한 내용이 있어요"
    case .other: "기타"
    }
  }
}

/// 신고 본문. `detail`은 비면 싣지 않는다(기타는 꼭 넣는다)
nonisolated struct ProfileReportBody: Encodable, Sendable {
  let handle: String
  let reason: String
  let detail: String?
}

/// 팀 초대 · 합류 요청 메시지 신고 본문(받은 쪽만, 메시지가 있을 때만)
nonisolated struct TeamInvitationReportBody: Encodable, Sendable {
  let invitationId: String
  let reason: String
  let detail: String?
}

nonisolated enum ReportText {
  /// 자세한 내용의 최대 글자 수(유니코드 문자)
  static let detailLimit = 500

  /// 신고를 보낸다. 실패하면 문구를 돌려준다
  static func send(
    handle: String, reason: ReportReason, detail: String, using session: SessionStore
  ) async -> String? {
    let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
    #if DEBUG
      if DebugFixtures.isOn { return nil }
    #endif
    do {
      let _: ReportReceipt = try await session.send(
        APIRequest(
          method: .post, path: "/v1/reports/profiles",
          body: ProfileReportBody(
            handle: handle.lowercased(), reason: reason.rawValue,
            detail: trimmed.isEmpty ? nil : trimmed)))
      return nil
    } catch SessionError.signedOut {
      return "로그인한 뒤 신고할 수 있어요"
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch let error as APIError {
      switch (error.status, error.code) {
      case (_, "REPORT_ALREADY_PENDING"): return "이미 신고한 사람이에요. 운영팀이 살펴보고 있어요"
      case (_, "PROFILE_NOT_FOUND"): return "프로필을 찾을 수 없어요. 핸들이 바뀌었거나 탈퇴한 사람이에요"
      default: return "신고하지 못했어요. 다시 시도해 주세요"
      }
    } catch {
      return "신고하지 못했어요. 다시 시도해 주세요"
    }
  }

  /// 받은 팀 초대 · 합류 요청의 메시지를 신고한다. 실패하면 문구를 돌려준다
  static func sendInvitation(
    _ invitationID: String, reason: ReportReason, detail: String, using session: SessionStore
  ) async -> String? {
    let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
    #if DEBUG
      if DebugFixtures.isOn { return nil }
    #endif
    do {
      let _: ReportReceipt = try await session.send(
        APIRequest(
          method: .post, path: "/v1/reports/team-invitations",
          body: TeamInvitationReportBody(
            invitationId: invitationID, reason: reason.rawValue,
            detail: trimmed.isEmpty ? nil : trimmed)))
      return nil
    } catch SessionError.signedOut {
      return "로그인한 뒤 신고할 수 있어요"
    } catch APIError.transport {
      return "인터넷 연결을 확인하고 다시 시도해 주세요"
    } catch let error as APIError {
      switch error.code {
      case "REPORT_ALREADY_PENDING": return "이미 신고한 메시지예요. 운영팀이 살펴보고 있어요"
      case "INVITATION_NOT_FOUND": return "메시지를 찾을 수 없어요. 팀이 해체됐거나 초대가 사라졌어요"
      default: return "신고하지 못했어요. 다시 시도해 주세요"
      }
    } catch {
      return "신고하지 못했어요. 다시 시도해 주세요"
    }
  }

  private nonisolated struct ReportReceipt: Decodable, Sendable {
    let id: String
  }
}
