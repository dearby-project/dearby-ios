import SwiftUI

@main
struct DearbyApp: App {
  @State private var router = AppRouter()

  init() {
    // 서버 주소 설정이 잘못됐으면 첫 요청이 아니라 실행하자마자 멈춘다
    _ = AppConfig.current
  }

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(router)
        .onOpenURL { router.open($0) }
    }
  }
}
