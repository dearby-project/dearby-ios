import GoogleSignIn
import SwiftUI

@main
struct DearbyApp: App {
  @State private var router = AppRouter()
  @State private var session: SessionStore
  @State private var profile: MyProfileStore
  @State private var projects: ProjectsStore
  @State private var cards: CardsStore
  /// 받은 명함 목록. QR 탭(찍힌 뒤 그 사람을 찾는다)과 연락처 탭이 함께 쓴다
  @State private var received = ReceivedCardsStore()
  /// 내 알림(홈 종 배지 · 알림 목록 · 푸시를 누른 뒤 읽음)
  @State private var notifications = NotificationsStore()
  /// 내 차단 목록(⋯ 메뉴의 차단하기 · 차단 풀기, 설정 › 차단한 사람)
  @State private var blocks = BlocksStore()
  /// 오늘 걸친 내 시간표 칸(홈의 오늘 카드와 잠금 화면의 진행 중 표시가 함께 쓴다)
  @State private var today = TodayTimetableStore()
  /// 오늘의 맞춤 대기열(홈 · 발견의 진입 카드와 전체 화면 커버가 함께 쓴다)
  @State private var queue = MatchQueueModel()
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
      Group {
        if let screen = DebugFixtures.value("SCREEN").flatMap(DebugScreen.init(rawValue:)) {
          DebugScreenView(screen: screen)
        } else {
          RootView()
        }
      }
      // 큰 글씨로 캡처할 때(`DEARBY_FIXTURE_TEXT=large`): 기기 설정을 바꾸지 않고 접근성 아주 큰 글씨로 그린다
      .dynamicTypeSize(
        DebugFixtures.value("TEXT") == "large"
          ? DynamicTypeSize.accessibility3...DynamicTypeSize.accessibility3
          : DynamicTypeSize.xSmall...DynamicTypeSize.accessibility5)
    #else
      RootView()
    #endif
  }

  var body: some Scene {
    WindowGroup {
      root
        // 아래 `.environment`보다 안쪽에 둔다(바깥에 붙인 수정자는 안쪽의 환경 값을 읽지 못한다)
        .todayLiveActivitySync()
        .environment(router)
        .environment(session)
        .environment(profile)
        .environment(projects)
        .environment(cards)
        .environment(received)
        .environment(notifications)
        .environment(blocks)
        .environment(today)
        .environment(queue)
        .onOpenURL { url in
          // Google SDK가 돌려받는 주소는 SDK가 처리하고 나머지만 라우터로 보낸다
          if !GIDSignIn.sharedInstance.handle(url) { router.open(url) }
        }
    }
  }
}
