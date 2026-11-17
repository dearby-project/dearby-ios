import Foundation

/// 알림 하나(서버 notification.md "알림 기록"): 받는 사람에게 보낸 때의 글이다. 글은 서버가 짓고 화면은 그대로 그린다
nonisolated struct AppNotification: Decodable, Identifiable, Equatable, Sendable {
  let id: String
  /// 알림 종류(`RECRUITMENT_OPENED` · `CARD_EXCHANGED` …). 모르는 값도 문자열 그대로 받는다
  let type: String
  /// 한 줄에서 굵게 그릴 앞부분(활동 · 조직 · 사람 이름)
  let subject: String
  /// 목록 한 줄의 글. 늘 `subject`로 시작한다
  let message: String
  let iconUrl: String?
  let thumbnailUrl: String?
  let activityId: String?
  let data: [String: String]
  let createdAt: Date
  var readAt: Date?

  var isUnread: Bool { readAt == nil }

  /// `message`에서 굵게 그릴 앞부분과 나머지. 서버가 약속을 어겨 `subject`로 시작하지 않으면 전체를 보통 굵기로 둔다
  var messageParts: (bold: String, rest: String) {
    guard !subject.isEmpty, message.hasPrefix(subject) else { return ("", message) }
    return (subject, String(message.dropFirst(subject.count)))
  }

  var target: NotificationTarget {
    NotificationTarget(type: type, activityID: activityId, data: data)
  }

  /// 선발 결과 묻기(`STAGE_QUESTION`)의 답할 거리: 묻는 일정과 통과 · 탈락 버튼이 남길 선택지(탈락 선택지가 없으면 nil)
  var stageQuestion: StageQuestion? { StageQuestion(type: type, data: data) }

  enum CodingKeys: String, CodingKey {
    case id, type, subject, message, iconUrl, thumbnailUrl, activityId, data, createdAt, readAt
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    type = try container.decode(String.self, forKey: .type)
    subject = try container.decode(String.self, forKey: .subject)
    message = try container.decode(String.self, forKey: .message)
    iconUrl = try container.decodeIfPresent(String.self, forKey: .iconUrl)
    thumbnailUrl = try container.decodeIfPresent(String.self, forKey: .thumbnailUrl)
    activityId = try container.decodeIfPresent(String.self, forKey: .activityId)
    data = try container.decodeIfPresent([String: String].self, forKey: .data) ?? [:]
    createdAt = try container.decode(Date.self, forKey: .createdAt)
    readAt = try container.decodeIfPresent(Date.self, forKey: .readAt)
  }
}

/// `GET /v1/notifications/me`의 한 쪽
nonisolated struct NotificationPage: Decodable, Sendable {
  let items: [AppNotification]
  let totalCount: Int
}

nonisolated struct NotificationUnreadCount: Decodable, Sendable {
  let unreadCount: Int
}

/// 읽음 본문(`PATCH /v1/notifications/{id}` · `/me`). 서버는 `true`만 받는다
nonisolated struct NotificationReadBody: Encodable, Sendable {
  let read = true
}

/// 알림 설정(`/v1/notification-settings/me`). 푸시만 켜고 끈다(꺼도 목록에는 남는다)
nonisolated struct NotificationSettings: Codable, Equatable, Sendable {
  /// 모집 › 새 모집 알림(`NEW_RECRUITMENT`)
  var newRecruitment: Bool
  /// 내 활동 › 선발 결과 묻기(`STAGE_QUESTION`)
  var stageQuestion: Bool
  /// 행사 당일 › 행사 진행 중 표시. 서버는 쓰지 않고 Android 스위치를 기기마다 같게 두려고 저장한다(iOS는 그리지 않는다)
  var eventInProgress: Bool
}

/// 바꿀 칸만 보내는 `PATCH /v1/notification-settings/me` 본문
nonisolated struct NotificationSettingsPatch: Encodable, Sendable {
  var newRecruitment: Bool?
  var stageQuestion: Bool?
}

/// 알림을 누르면 열 곳(서버 notification.md "종류", card-exchange.md "알림").
/// 목록의 줄과 시스템 알림이 같은 규칙을 쓴다
nonisolated enum NotificationTarget: Equatable, Sendable {
  /// 활동 상세(`RECRUITMENT_OPENED`, 팔로우한 조직 · 시리즈의 새 모집 `NEW_RECRUITMENT`(`activityId`가 새 모집의 활동이다, 서버 follow.md), 회차 취소 `OCCURRENCE_CANCELLED` · 쉬는 날 `OCCURRENCE_SKIPPED`(일정 카드에 바뀐 일정과 쉬는 날이
  /// 보인다), 모르는 종류도 `activityId`가 있으면)
  case activity(String)
  /// 활동 상세에서 그 과제를 띄운다(`ASSIGNMENT_POSTED` · `ASSIGNMENT_DUE`)
  case assignment(activityID: String, assignmentID: String)
  /// 그 사람에게서 받은 명함(`CARD_EXCHANGED`의 `receivedCardId`)
  case receivedCard(String)
  /// 상대의 프로필(`CARD_EXCHANGED`인데 아직 받은 명함이 없다)
  case profile(String)
  /// QR 탭(가입하지 않은 사람이 내 명함을 받았다. 건넨 명함을 거두는 곳)
  case qr
  /// 조직 화면(동아리 등록 요청이 승인됨 `CLUB_REQUEST_RESULT`)
  case organization(String)
  /// 설정 › 소속의 내 동아리 등록 요청(거절됨, 또는 조직을 모를 때)
  case clubRequests
  /// 지난 활동 추가 화면(`PAST_ACTIVITY_REQUEST_RESULT`가 반려됐다: 내 등록 요청의 반려 사유가 거기 보인다)
  case pastActivityRequests
  /// 누를 곳이 없다
  case none

  init(type: String, activityID: String?, data: [String: String]) {
    if type == "CLUB_REQUEST_RESULT" {
      if data["result"] == "APPROVED", let id = data["organizationId"], !id.isEmpty {
        self = .organization(id)
      } else {
        self = .clubRequests
      }
      return
    }
    // 지난 활동 추가(서버 notification.md): 이어졌으면 그 활동의 상세, 반려면 내 등록 요청 목록.
    // `CONFIRMATION_REQUESTED`(호스트용, 앱에 호스트 화면이 없다) · `CONFIRMATION_RESULT`는 활동 상세다(아래 기본 규칙)
    if type == "PAST_ACTIVITY_REQUEST_RESULT" {
      if data["result"] == "LINKED", let activityID, !activityID.isEmpty {
        self = .activity(activityID)
      } else {
        self = .pastActivityRequests
      }
      return
    }
    if type == "CARD_EXCHANGED" {
      if data["guest"] == "true" {
        self = .qr
      } else if let id = data["receivedCardId"], !id.isEmpty {
        self = .receivedCard(id)
      } else if let handle = data["handle"], !handle.isEmpty {
        self = .profile(handle)
      } else {
        self = .qr
      }
      return
    }
    if type.hasPrefix("ASSIGNMENT_"), let activityID, !activityID.isEmpty,
      let assignmentID = data["assignmentId"], !assignmentID.isEmpty
    {
      self = .assignment(activityID: activityID, assignmentID: assignmentID)
    } else if let activityID, !activityID.isEmpty {
      self = .activity(activityID)
    } else {
      self = .none
    }
  }
}

/// 시스템 알림(푸시)의 `data` 키(서버 notification.md "페이로드"). `aps` 밖의 문자열 키만 담는다
nonisolated struct PushPayload: Equatable, Sendable {
  let type: String
  let notificationID: String?
  let activityID: String?
  let data: [String: String]
  /// 누른 행동 버튼(`PASSED` · `FAILED`). 알림 자체를 눌렀으면 nil
  let action: String?

  init(userInfo: [AnyHashable: Any], action: String? = nil) {
    var data: [String: String] = [:]
    for (key, value) in userInfo {
      guard let key = key as? String, key != "aps", let value = value as? String else { continue }
      data[key] = value
    }
    type = data["type"] ?? ""
    notificationID = data["notificationId"]
    activityID = data["activityId"]
    self.data = data
    self.action = action
  }

  var target: NotificationTarget {
    NotificationTarget(type: type, activityID: activityID, data: data)
  }
}

/// 선발 결과 묻기(서버 notification.md "선발 결과 묻기"): `data.scheduleId`의 단계에 통과 · 탈락을 바로 남긴다.
/// 통과는 `passedStatusOptionId`, 탈락은 `failedStatusOptionId`(그 일정에 탈락 선택지가 없으면 빠진다), `round`는 1(첫 묻기) · 2(다시 묻기)
nonisolated struct StageQuestion: Equatable, Sendable {
  let scheduleID: String
  let passedOptionID: String?
  let failedOptionID: String?

  init?(type: String, data: [String: String]) {
    guard type == "STAGE_QUESTION", let schedule = data["scheduleId"], !schedule.isEmpty else {
      return nil
    }
    scheduleID = schedule
    passedOptionID = data["passedStatusOptionId"].flatMap { $0.isEmpty ? nil : $0 }
    failedOptionID = data["failedStatusOptionId"].flatMap { $0.isEmpty ? nil : $0 }
  }

  /// 행동(`PASSED` · `FAILED`)이 남길 선택지
  func optionID(for kind: String) -> String? {
    kind == "PASSED" ? passedOptionID : kind == "FAILED" ? failedOptionID : nil
  }
}
