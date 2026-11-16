import Foundation

/// 서버로 나가는 요청 하나. 경로는 서버 문서와 같게 `/v1/...`을 그대로 적는다.
nonisolated struct APIRequest: Sendable {
  enum Method: String, Sendable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
  }

  var method: Method
  var path: String
  var query: [URLQueryItem] = []
  /// JSON(camelCase)으로 보낸다
  var body: (any Encodable & Sendable)?
  /// 로그인한 사용자용 경로에만 붙인다. 로그인·refresh·nonce에는 만료된 토큰이라도 붙이지 않는다(서버가 401을 낸다)
  var accessToken: String?
  /// 받을 모양(`Accept`). 파일을 받는 경로만 바꾼다(캘린더 파일은 `text/calendar`)
  var accept = "application/json"
}

/// 서버 API 클라이언트. 오류는 `APIError`로 던진다.
/// 토큰 보관과 401일 때 refresh 한 번은 이 위에서 로그인 쪽이 맡는다(docs/api/auth.md "앱 동작").
nonisolated struct APIClient: Sendable {
  let origin: URL
  let session: URLSession

  init(origin: URL = AppConfig.current.apiOrigin, session: URLSession = .shared) {
    self.origin = origin
    self.session = session
  }

  /// 본문이 있는 성공 응답(200)을 해석한다
  func send<Response: Decodable & Sendable>(
    _ request: APIRequest, as type: Response.Type = Response.self
  ) async throws -> Response {
    let data = try await perform(request)
    do {
      return try Self.decoder().decode(Response.self, from: data)
    } catch {
      throw APIError.decoding(String(describing: error))
    }
  }

  /// 본문이 없는 성공 응답(204 등)
  func send(_ request: APIRequest) async throws {
    _ = try await perform(request)
  }

  /// 본문을 해석하지 않고 그대로 받는다(파일)
  func data(_ request: APIRequest) async throws -> Data {
    try await perform(request)
  }

  private func perform(_ request: APIRequest) async throws -> Data {
    let urlRequest = try makeURLRequest(request)
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: urlRequest)
    } catch let error as URLError {
      if error.code == .cancelled { throw CancellationError() }
      throw APIError.transport(error)
    }
    guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
    guard (200..<300).contains(http.statusCode) else {
      let problem = try? Self.decoder().decode(ProblemDetail.self, from: data)
      throw APIError.http(status: http.statusCode, problem: problem)
    }
    return data
  }

  private func makeURLRequest(_ request: APIRequest) throws -> URLRequest {
    guard var components = URLComponents(url: origin, resolvingAgainstBaseURL: false) else {
      throw APIError.invalidResponse
    }
    components.path = request.path
    components.queryItems = request.query.isEmpty ? nil : request.query
    // `+`는 쿼리 허용 문자라 그대로 남지만 서버(Spring)는 공백으로 읽는다. 값 안의 `+`(주소 등)가 바뀌지 않게 인코딩한다
    if !request.query.isEmpty {
      components.percentEncodedQuery = components.percentEncodedQuery?.replacing("+", with: "%2B")
    }
    guard let url = components.url else { throw APIError.invalidResponse }

    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = request.method.rawValue
    urlRequest.setValue(request.accept, forHTTPHeaderField: "Accept")
    // 앱 문구가 한국어뿐인 동안 분류 이름(직무 · 직급)도 한국어로 받는다. 서버는 헤더가 없으면 영어 이름을 먼저 준다.
    // 기기 언어(URLSession이 자동으로 붙인다)를 따르면 문구는 한국어인데 이름만 영어로 섞인다
    urlRequest.setValue("ko", forHTTPHeaderField: "Accept-Language")
    if let accessToken = request.accessToken {
      urlRequest.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    }
    if let body = request.body {
      urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
      let encoder = JSONEncoder()
      encoder.dateEncodingStrategy = .iso8601
      urlRequest.httpBody = try encoder.encode(body)
    }
    return urlRequest
  }

  /// 시각은 ISO 8601이다(소수 초가 있거나 없을 수 있다)
  static func decoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let text = try decoder.singleValueContainer().decode(String.self)
      if let date = try? Date(text, strategy: .iso8601) { return date }
      if let date = try? Date(
        text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
      {
        return date
      }
      throw DecodingError.dataCorrupted(
        .init(codingPath: decoder.codingPath, debugDescription: "ISO 8601 시각이 아닙니다: \(text)"))
    }
    return decoder
  }
}
