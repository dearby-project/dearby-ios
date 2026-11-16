import Foundation
import Observation

/// 토큰 없이 부르는 공개 조회 한 건(`GET /v1/programs/{id}`, `GET /v1/organizations/{id}`). 화면마다 하나씩 만들어 쓴다.
/// 다시 묻는 동안과 다시 묻기가 실패했을 때는 이미 보이는 값을 그대로 둔다. 요청은 기다리는 화면이 취소돼도 끝까지 간다
@Observable
final class PublicDetailStore<Value: Decodable & Sendable> {
  enum Status {
    case loading
    case loaded(Value)
    /// 없는 대상(404)이거나 id 모양이 틀리다(400)
    case notFound
    case failed(String)
  }

  private(set) var status: Status = .loading
  @ObservationIgnored private let path: String
  /// 실패 문구에 쓰는 대상 이름(`프로그램`, `조직`)
  @ObservationIgnored private let subject: String
  @ObservationIgnored private var generation = 0

  init(path: String, subject: String) {
    self.path = path
    self.subject = subject
  }

  var value: Value? {
    if case .loaded(let value) = status { value } else { nil }
  }

  var isNotFound: Bool {
    if case .notFound = status { true } else { false }
  }

  func load(using session: SessionStore) async {
    #if DEBUG
      if DebugFixtures.isOn, let fixture = DebugFixtures.program(path: path) as? Value {
        status = .loaded(fixture)
        return
      }
    #endif
    generation += 1
    let started = generation
    if value == nil { status = .loading }
    let path = path
    let result: Result<Value, any Error> = await Task {
      do {
        return .success(
          try await session.sendPublic(APIRequest(method: .get, path: path), as: Value.self))
      } catch {
        return .failure(error)
      }
    }.value
    guard started == generation else { return }
    switch result {
    case .success(let value):
      status = .loaded(value)
    case .failure(let error):
      if LoadFailure.isNotFound(error) {
        status = .notFound
      } else if value == nil {
        status = .failed(LoadFailure.message(for: error, subject: subject))
      }
    }
  }
}
