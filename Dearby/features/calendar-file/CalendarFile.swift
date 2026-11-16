import Foundation

/// 활동의 일정을 캘린더 파일(ics) 하나로 받는다(계약 02 "캘린더로 내보내기"의 "파일로 받기", 서버 calendar-feed.md "파일로 받기":
/// `GET /v1/activities/{id}/calendar.ics?trackIds=`). 받은 때의 내용이라 바뀌어도 반영되지 않는다(반영은 구독 주소).
/// * 로그인했으면 토큰을 붙인다: 확정된 참가자면 서버가 내 구분으로 해석한 일정을 바쁨으로, 접속 링크와 함께 준다
/// * 아니면 토큰 없이 고른 트랙(`trackIds`)으로: 공통 일정과 그 트랙의 일정이 한가함으로 온다
/// * 승인이 필요한 활동은 확정된 뒤에만 된다(409 `NOT_CONFIRMED`)
/// 받은 파일은 임시 폴더에 `활동 이름.ics`로 둔다(화면이 미리 보기와 공유 시트로 연다)
enum CalendarFile {
  /// 받지 못했을 때 보일 문장
  struct Failure: Error, Equatable {
    let message: String
  }

  static let notConfirmedMessage = "참가가 확정되면 받을 수 있어요"

  static func download(
    activityID: String, name: String, trackIDs: [String], using session: SessionStore
  ) async throws(Failure) -> URL {
    let data: Data
    do {
      data = try await fetch(activityID: activityID, trackIDs: trackIDs, using: session)
    } catch {
      throw Failure(message: message(for: error))
    }
    do {
      return try save(data, name: name)
    } catch {
      throw Failure(message: "파일을 만들지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }

  private static func fetch(
    activityID: String, trackIDs: [String], using session: SessionStore
  ) async throws -> Data {
    #if DEBUG
      if DebugFixtures.isOn { return Data(DebugFixtures.calendarFile.utf8) }
    #endif
    var request = APIRequest(
      method: .get, path: "/v1/activities/\(activityID)/calendar.ics",
      query: trackIDs.isEmpty
        ? [] : [URLQueryItem(name: "trackIds", value: trackIDs.joined(separator: ","))])
    // 실패는 문제 상세(JSON)로 온다
    request.accept = "text/calendar, application/problem+json, application/json"
    if session.userID != nil {
      do {
        return try await session.sendData(request)
      } catch SessionError.signedOut {
        // 그 사이 로그아웃했으면 방문자로 받는다
      }
    }
    return try await session.sendPublicData(request)
  }

  static func message(for error: any Error) -> String {
    switch error {
    case let error as APIError where error.status == 409:
      notConfirmedMessage
    case let error as APIError where error.status == 404:
      "받을 일정이 없어요"
    case APIError.transport:
      "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.status == 429:
      "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
    default:
      "캘린더 파일을 받지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  /// 임시 폴더의 새 하위 폴더에 `이름.ics`로 쓴다(이름에 쓸 수 없는 글자는 바꾼다)
  private static func save(_ data: Data, name: String) throws -> URL {
    let folder = FileManager.default.temporaryDirectory
      .appending(path: "calendar-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let safe = name.map { "/\\:?%*|\"<>".contains($0) ? "-" : $0 }
    let base = String(safe).trimmingCharacters(in: .whitespacesAndNewlines)
    let url = folder.appending(path: "\(base.isEmpty ? "일정" : String(base.prefix(80))).ics")
    try data.write(to: url, options: .atomic)
    return url
  }
}
