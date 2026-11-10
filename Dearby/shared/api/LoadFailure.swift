import Foundation

/// 조직 · 프로그램 화면을 불러오지 못했을 때 사용자에게 보이는 문구. 공개 경로라 401은 오지 않는다.
/// 활동 쪽과 달리 어느 대상을 못 불러왔는지(`subject`)를 말한다
nonisolated enum LoadFailure {
  static func message(for error: Error, subject: String) -> String {
    switch error {
    case APIError.transport: "인터넷 연결을 확인하고 다시 시도해 주세요"
    case let error as APIError where error.status == 429: "요청이 너무 많아요. 잠시 뒤 다시 시도해 주세요"
    default: "\(subject)을 불러오지 못했어요. 잠시 뒤 다시 시도해 주세요"
    }
  }

  /// 없는 대상: 지워졌거나(404) 주소의 id 모양이 틀리다(400)
  static func isNotFound(_ error: Error) -> Bool {
    guard case let error as APIError = error else { return false }
    return error.status == 404 || error.status == 400
  }
}
