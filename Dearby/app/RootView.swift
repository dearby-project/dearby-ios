import SwiftUI

/// 앱의 루트: 탭 네 개. 탭 막대는 탭 루트에서만 보이고 상세·안쪽 화면·전체 화면 모달에서는 숨긴다(시안 ①-s).
/// 루트에서 아래로 스크롤하면 탭 막대가 줄어들고 맨 위로 오면 원래대로 돌아온다.
struct RootView: View {
  @Environment(AppRouter.self) private var router

  var body: some View {
    @Bindable var router = router
    TabView(selection: $router.selectedTab) {
      Tab("홈", systemImage: "house", value: .home) { HomeView() }
      Tab("발견", systemImage: "magnifyingglass", value: .discover) { DiscoverView() }
      Tab("명함", systemImage: "person.crop.rectangle", value: .cards) { CardsView() }
      Tab("내 프로필", systemImage: "person.crop.circle", value: .profile) { MyProfileView() }
    }
    .tabBarMinimizeBehavior(.onScrollDown)
  }
}

#Preview("라이트") {
  RootView().environment(AppRouter())
}

#Preview("다크") {
  RootView().environment(AppRouter()).preferredColorScheme(.dark)
}
