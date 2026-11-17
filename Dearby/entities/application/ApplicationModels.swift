import Foundation

// 앱 참여 신청과 지원서(서버 participation.md "앱 참여 신청" · "지원서 질문과 답변", 계약 02 "신청의 상태").
// 앱에서 참여하는 활동(`joinMode` `INSTANT` · `APPROVAL`)은 바깥 신청 링크 대신 Dearby에 신청한다

/// 지원서 질문의 종류. 모르는 값은 한 줄 글로 받는다(답 칸이 깨지지 않게)
nonisolated enum ApplicationQuestionKind: String, Hashable, Sendable {
  case shortText = "SHORT_TEXT"
  case longText = "LONG_TEXT"
  case singleChoice = "SINGLE_CHOICE"
  case multipleChoice = "MULTIPLE_CHOICE"
  case link = "LINK"

  /// 글 한 칸의 최대 글자 수(유니코드 문자). 고르는 질문은 nil
  var limit: Int? {
    switch self {
    case .shortText: 200
    case .longText: 5000
    case .link: 500
    case .singleChoice, .multipleChoice: nil
    }
  }

  var isChoice: Bool { self == .singleChoice || self == .multipleChoice }
}

extension ApplicationQuestionKind: Decodable {
  nonisolated init(from decoder: any Decoder) throws {
    let text = try decoder.singleValueContainer().decode(String.self)
    self = ApplicationQuestionKind(rawValue: text) ?? .shortText
  }
}

/// 지원서 질문 하나(`GET /v1/activities/{id}/questions`의 항목)
nonisolated struct ApplicationQuestion: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let kind: ApplicationQuestionKind
  let title: String
  let description: String?
  let required: Bool
  let options: [String]
}

/// 한 활동의 지원서 질문(보낸 순서가 지원서의 순서)
nonisolated struct ApplicationQuestionSet: Decodable, Sendable {
  let questions: [ApplicationQuestion]
}

/// 낸 답 하나(내 신청의 `answers`). 글 질문은 `text`, 고르는 질문은 `choices`
nonisolated struct SubmittedAnswer: Decodable, Hashable, Sendable {
  let questionId: String
  let kind: ApplicationQuestionKind
  let title: String
  let text: String?
  let choices: [String]
}

/// 내 신청과 답(`GET /v1/my-applications/{activityId}`). 신청이 없으면 404 `APPLICATION_NOT_FOUND`
nonisolated struct MyApplication: Decodable, Sendable {
  let activityId: String
  let approvalStatus: MyApprovalStatus
  let trackIds: [String]
  let answers: [SubmittedAnswer]
}

/// 신청 본문(`POST /v1/activities/{id}/applications`). `answers`를 빼면 저장된 답 그대로다(트랙만 바꾸기)
nonisolated struct ApplicationBody: Encodable, Sendable {
  let trackIds: [String]
  let answers: [AnswerBody]?
}

/// 보낼 답 하나. 글 질문은 `text`, 고르는 질문은 `choices`만 싣는다
nonisolated struct AnswerBody: Encodable, Sendable {
  let questionId: String
  var text: String?
  var choices: [String]?
}

/// 답 칸 하나의 값: 글 질문은 글, 고르는 질문은 고른 선택지
nonisolated struct AnswerDraft: Hashable, Sendable {
  var text = ""
  var choices: [String] = []

  init(text: String = "", choices: [String] = []) {
    self.text = text
    self.choices = choices
  }

  /// 낸 답에서 시작한다(거절 뒤 다시 신청 · 답 고치기)
  init(_ answer: SubmittedAnswer?) {
    text = answer?.text ?? ""
    choices = answer?.choices ?? []
  }

  var isEmpty: Bool {
    text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && choices.isEmpty
  }
}

/// 신청 시트의 문구와 검사(웹 features/join-activity와 같은 글)
nonisolated enum ApplicationText {
  /// 답 칸 하나의 문제. 없으면 nil
  static func problem(_ question: ApplicationQuestion, _ draft: AnswerDraft) -> String? {
    if draft.isEmpty { return question.required ? "꼭 답해 주세요" : nil }
    let text = draft.text.trimmingCharacters(in: .whitespacesAndNewlines)
    if let limit = question.kind.limit, text.count > limit {
      return "\(limit)자까지 쓸 수 있어요"
    }
    if question.kind == .link, !text.lowercased().hasPrefix("https://") {
      return "https로 시작하는 주소를 넣어 주세요"
    }
    return nil
  }

  /// 보낼 답(빈 답은 싣지 않는다. 고른 것은 선택지 순서로)
  static func body(_ questions: [ApplicationQuestion], _ drafts: [String: AnswerDraft])
    -> [AnswerBody]
  {
    questions.compactMap { question in
      guard let draft = drafts[question.id], !draft.isEmpty else { return nil }
      if question.kind.isChoice {
        return AnswerBody(
          questionId: question.id,
          choices: question.options.filter { draft.choices.contains($0) })
      }
      return AnswerBody(
        questionId: question.id, text: draft.text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
  }

  /// 낸 답 한 줄의 글(고른 것은 쉼표로)
  static func answerText(_ answer: SubmittedAnswer) -> String {
    answer.kind.isChoice ? answer.choices.joined(separator: ", ") : (answer.text ?? "")
  }

  /// 모집이 끝난 뒤 트랙을 바꾸려 했다(409 `TRACK_CHANGE_CLOSED`, 계약 02 "그 뒤에는 호스트만 바꿉니다")
  static let trackChangeClosed = "모집이 끝나서 트랙을 바꿀 수 없어요. 바꾸려면 호스트에게 요청해 주세요"

  /// 팀으로 낸 신청의 트랙을 혼자 바꾸려 했다(409 `TEAM_APPLICATION`)
  static let teamApplication = "팀으로 낸 신청은 팀장이 바꿔요"

  /// 고른 트랙의 정원이 찼다(409 `TRACK_FULL`). 본문의 `trackName`이 있으면 그 이름을 넣는다(웹 join-flow와 같은 글)
  static func trackFull(_ error: APIError?) -> String {
    if let name = error?.problem?.trackName?.trimmingCharacters(in: .whitespaces), !name.isEmpty {
      return "\(name) 정원이 찼어요. 다른 트랙을 골라 주세요"
    }
    return "고른 트랙의 정원이 찼어요. 다른 트랙을 골라 주세요"
  }

  /// 409 `TRACK_FULL`이 가리키는 트랙: 본문의 `trackId`, 옛 서버는 `detail` 끝의 id
  static func fullTrackID(_ error: APIError) -> String? {
    error.problem?.trackId ?? trailingID(error)
  }

  /// 신청이 실패했을 때 시트 아래에 보일 글. 칸 하나를 짚는 400(필수 답 · 형식)과 `TRACK_FULL`은 부르는 쪽이 그 자리에 따로 보인다
  static func failure(_ error: Error) -> String {
    switch error {
    case APIError.transport: return "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError:
      switch error.code {
      case "ANSWER_REQUIRED": return "꼭 답해야 하는 질문이 있어요"
      case "APPLICATION_DECIDED": return "개설자가 결정한 신청은 답을 고칠 수 없어요"
      case "FULL": return "정원이 찼어요"
      case "TRACK_FULL": return trackFull(error)
      case "RECRUITMENT_NOT_OPEN": return "모집 중이 아니에요"
      case "APPLICATION_REJECTED": return "이 활동에는 다시 참여할 수 없어요"
      case "TRACK_CHANGE_CLOSED": return trackChangeClosed
      case "TEAM_APPLICATION": return teamApplication
      case "TEAM_ONLY": return "이 활동은 팀으로만 지원받아요"
      case "IN_TEAM": return "팀에 든 사람은 팀으로 지원해요. 팀장이 지원하면 함께 신청돼요"
      default:
        if error.status == 429 { return "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요" }
        if error.status == 400 { return "답의 형식이 맞지 않아요" }
        return "참여하지 못했어요. 다시 시도해 주세요"
      }
    default: return "참여하지 못했어요. 다시 시도해 주세요"
    }
  }

  /// `detail` 끝의 id(서버가 `ANSWER_REQUIRED` · `TRACK_FULL`에서 그 질문 · 트랙 id를 문장 끝에 붙인다)
  static func trailingID(_ error: APIError) -> String? {
    guard let detail = error.detail else { return nil }
    let last = detail.split(whereSeparator: { $0 == " " || $0 == ":" }).last.map(String.init)
    return last?.trimmingCharacters(in: CharacterSet(charactersIn: ".)"))
  }
}
