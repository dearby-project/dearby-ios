import Foundation

/// 목록 끝에서 다음 쪽을 이어 받는 상태(홈의 활동 목록 · 프로그램 화면의 활동 · 조직 화면의 프로그램이 함께 쓴다)
nonisolated enum LoadMoreState: Equatable, Sendable {
  case idle
  case loading
  /// 이어 받기가 실패했다. 자동으로 다시 하지 않고 사용자가 누르면 다시 한다
  case failed
}
