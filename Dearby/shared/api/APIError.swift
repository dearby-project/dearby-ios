import Foundation

/// 서버의 오류 본문(RFC 9457 ProblemDetail). `detail`은 사용자에게 보여도 되는 문장이고,
/// 앱이 경우를 나눠야 할 때만 `code`가 붙는다. 앱은 상태 코드와 `code`로 분기하고 `detail`은 안내 문구로만 쓴다.
nonisolated struct ProblemDetail: Decodable, Equatable, Sendable {
  let type: String?
  let title: String?
  let status: Int?
  let detail: String?
  let instance: String?
  let code: String?
  /// 409 `TRACK_FULL`이 가리키는 트랙의 id와 이름(서버 team.md "팀의 선발", 2026-11-17). 다른 오류와 옛 서버에는 없다
  let trackId: String?
  let trackName: String?
}

nonisolated enum APIError: Error, Sendable {
  /// 서버가 2xx가 아닌 상태로 답했다. 본문이 ProblemDetail이 아니면(프록시의 HTML 등) `problem`이 비어 있다
  case http(status: Int, problem: ProblemDetail?)
  /// 연결·시간 초과 같은 네트워크 오류
  case transport(URLError)
  /// 2xx인데 본문이 기대한 모양이 아니다
  case decoding(String)
  /// HTTP 응답이 아니다
  case invalidResponse

  /// 상태 코드(`http`일 때만)
  var status: Int? {
    if case .http(let status, _) = self { status } else { nil }
  }

  /// 서버의 오류 본문(`http`이고 본문이 ProblemDetail일 때만)
  var problem: ProblemDetail? {
    if case .http(_, let problem) = self { problem } else { nil }
  }

  /// 서버가 붙인 `code`(`http`이고 본문이 있을 때만)
  var code: String? {
    if case .http(_, let problem) = self { problem?.code } else { nil }
  }

  /// 사용자에게 보여도 되는 서버 문장
  var detail: String? {
    if case .http(_, let problem) = self { problem?.detail } else { nil }
  }
}
