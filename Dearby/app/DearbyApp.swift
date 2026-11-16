import GoogleSignIn
import SwiftUI

@main
struct DearbyApp: App {
  @State private var router = AppRouter()
  @State private var session: SessionStore
  @State private var profile: MyProfileStore
  @State private var projects: ProjectsStore
  @State private var cards: CardsStore
  @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

  init() {
    // 서버 주소 설정이 잘못됐으면 첫 요청이 아니라 실행하자마자 멈춘다
    _ = AppConfig.current
    DearbySystemFonts.apply()
    let session = SessionStore()
    _session = State(initialValue: session)
    _profile = State(initialValue: MyProfileStore(session: session))
    _projects = State(initialValue: ProjectsStore(session: session))
    _cards = State(initialValue: CardsStore(session: session))
  }

  @ViewBuilder
  private var root: some View {
    #if DEBUG
      if let screen = DebugFixtures.value("SCREEN").flatMap(DebugScreen.init(rawValue:)) {
        DebugScreenView(screen: screen)
      } else {
        RootView()
      }
    #else
      RootView()
    #endif
  }

  var body: some Scene {
    WindowGroup {
      root
        .environment(router)
        .environment(session)
        .environment(profile)
        .environment(projects)
        .environment(cards)
        .onOpenURL { url in
          // Google SDK가 돌려받는 주소는 SDK가 처리하고 나머지만 라우터로 보낸다
          if !GIDSignIn.sharedInstance.handle(url) { router.open(url) }
        }
    }
  }
}
