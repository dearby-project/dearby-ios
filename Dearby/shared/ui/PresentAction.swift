/// 앱 한곳(루트)에 있는 시트를 아래 화면에서 여는 환경 값(`dismiss`처럼 `openLogin()`으로 부른다).
/// 시트를 띄우는 상태는 루트가 가지고, 화면은 무엇을 열지만 안다.
nonisolated struct PresentAction: Sendable {
  private let action: @MainActor @Sendable () -> Void

  init(_ action: @escaping @MainActor @Sendable () -> Void) {
    self.action = action
  }

  @MainActor func callAsFunction() {
    action()
  }
}
