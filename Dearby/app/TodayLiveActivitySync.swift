import SwiftUI

/// 앱이 앞에 있을 때 오늘을 받고 잠금 화면의 진행 중 표시를 맞춘다(계약 02 "잠금 화면의 진행 중 표시": 시간표가 바뀌거나 회차가 취소되면 앱이 다음에 열릴 때 고친다).
/// 앱 시작 · 계정 바뀜 · 포그라운드에 오늘을 다시 받고, 오늘 카드가 바뀔 때마다(홈이 새로 받은 것 포함) 맞춘다
private struct TodayLiveActivitySync: ViewModifier {
  @Environment(SessionStore.self) private var session
  @Environment(TodayTimetableStore.self) private var today
  @Environment(\.scenePhase) private var scenePhase

  func body(content: Content) -> some View {
    content
      .task(id: session.userID) { await refresh() }
      .onChange(of: scenePhase) { _, phase in
        if phase == .active { Task { await refresh() } }
      }
      .onChange(of: today.cards) { Task { await sync() } }
  }

  private func refresh() async {
    await today.load(using: session)
    await sync()
  }

  private func sync() async {
    // 오늘을 받기 전(요청 실패 · 계정이 바뀌는 중)에는 떠 있던 표시를 그대로 둔다
    guard today.isLoaded(for: session.userID) else { return }
    await TodayLiveActivityController.shared.sync(today.cards)
  }
}

extension View {
  func todayLiveActivitySync() -> some View {
    modifier(TodayLiveActivitySync())
  }
}
