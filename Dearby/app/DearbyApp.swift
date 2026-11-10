import SwiftUI

@main
struct DearbyApp: App {
  @State private var router = AppRouter()
  @State private var session: SessionStore
  @State private var profile: MyProfileStore

  init() {
    // 서버 주소 설정이 잘못됐으면 첫 요청이 아니라 실행하자마자 멈춘다
    _ = AppConfig.current
    let session = SessionStore()
    _session = State(initialValue: session)
    _profile = State(initialValue: MyProfileStore(session: session))
  }

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(router)
        .environment(session)
        .environment(profile)
        .onOpenURL { router.open($0) }
    }
  }
}
