import Foundation

/// 파일을 올리는 용도(서버 uploads.md "용도"). 대문자 이름 그대로 보낸다
nonisolated enum UploadPurpose: String, Encodable, Sendable {
  case profileImage = "PROFILE_IMAGE"
}

/// 올릴 주소(`POST /v1/uploads`의 201). `id`를 파일을 받는 API에 보낸다.
/// 순서: 이 주소를 받고 → 파일을 `put`으로 저장소에 올리고 → 받는 API에 `id`를 보낸다(서버 uploads.md "흐름")
nonisolated struct UploadTicket: Decodable, Sendable {
  let id: String
  let url: URL
  /// PUT에 그대로 붙일 헤더(지금은 `content-type` 하나)
  let headers: [String: String]

  /// 올릴 주소를 받는다. `size`는 올릴 파일의 바이트 수로 `put`에 넘기는 파일과 같아야 한다
  static func request(purpose: UploadPurpose, contentType: String, size: Int) -> APIRequest {
    APIRequest(
      method: .post, path: "/v1/uploads",
      body: Body(purpose: purpose, contentType: contentType, size: size))
  }

  /// 파일 바이트를 그대로 저장소(S3)에 올린다. 서버가 아니라 저장소로 가는 요청이라 `Authorization` · 쿠키를 붙이지 않고,
  /// `headers`에 없는 헤더도 붙이지 않는다(서명에 없으면 저장소가 거절한다). 본문은 길이를 아는 `Data`여야 한다.
  /// `URLSession.upload`는 `Upload-Complete` 같은 재개 업로드 헤더를 스스로 더하므로 `httpBody`로 보낸다.
  /// 저장소가 거절하면(403 등) `APIError.http`(본문 없음)이고, 새 주소부터 다시 받아야 한다
  func put(_ data: Data, session: URLSession = .shared) async throws {
    var request = URLRequest(url: url)
    request.httpMethod = "PUT"
    request.httpShouldHandleCookies = false
    request.httpBody = data
    for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
    let response: URLResponse
    do {
      (_, response) = try await session.data(for: request)
    } catch let error as URLError {
      if error.code == .cancelled { throw CancellationError() }
      throw APIError.transport(error)
    }
    guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
    guard (200..<300).contains(http.statusCode) else {
      throw APIError.http(status: http.statusCode, problem: nil)
    }
  }

  private struct Body: Encodable, Sendable {
    let purpose: UploadPurpose
    let contentType: String
    let size: Int
  }
}
