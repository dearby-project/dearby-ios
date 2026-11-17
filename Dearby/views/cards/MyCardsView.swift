import SwiftUI

/// 내 명함 관리(명함 탭 우상단 `내 명함`에서 push, 계약 05 "명함"): 명함을 5장까지 두고 그 가운데 하나가 기본 명함이다.
/// 줄을 누르면 그 명함의 이름 · 기본 명함 · 담을 항목을 고친다. 기본 명함이 맨 앞이고 나머지는 만든 순서다(서버 순서)
struct MyCardsView: View {
  @Environment(CardsStore.self) private var cards
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects

  var body: some View {
    ScrollView {
      VStack(spacing: 0) {
        switch cards.status {
        case .loaded(let list):
          DearbyGroupSection {
            ForEach(list) { card in
              NavigationLink(value: CardsRoute.editCard(card)) {
                CardSummaryRow(
                  card: card,
                  summary: CardItemCatalog.summary(
                    of: card, profile: profile.status.loadedProfile, projects: projects.projects)
                ) {
                  DearbyChevron()
                }
              }
            }
          }
          if list.count < CardLimits.cards {
            DearbyGroupSection {
              NavigationLink(value: CardsRoute.newCard) {
                DearbyAddRow(title: "새 명함")
              }
            }
          }
          Text(
            "명함은 \(CardLimits.cards)장까지 만들 수 있어요. 상대와 상황에 따라 다른 명함을 건네 보세요. 명함의 이름과 몇 장인지는 상대에게 보이지 않아요"
          )
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 16)
          .padding(.top, 8)
          // 건넨 명함(서버 card-exchange.md "건넨 명함"): 상대마다 바꾸기 · 거두기
          DearbyGroupSection {
            NavigationLink(value: CardsRoute.givenCards) {
              SettingsRow(title: "건넨 명함", systemImage: "paperplane", showsChevron: true)
            }
          }
        case .failed:
          ContentUnavailableView {
            Label("명함을 불러오지 못했어요", systemImage: "person.crop.rectangle")
          } actions: {
            Button("다시 불러오기") { Task { await cards.load() } }
              .buttonStyle(.dearby())
          }
          .padding(.top, 40)
        case .unknown, .loading:
          ProgressView().padding(.top, 40)
        }
      }
      // 줄의 누름 표시는 묶음의 다른 화면과 같게 `NavigationLink`의 기본 흐림이다
      .buttonStyle(.dearbyPress)
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 24)
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("내 명함")
    .toolbarVisibility(.hidden, for: .tabBar)
    .task {
      async let projectsLoaded: Void = loadProjectsIfNeeded()
      await cards.load()
      _ = await projectsLoaded
    }
  }

  private func loadProjectsIfNeeded() async {
    if case .loaded = projects.status {} else { await projects.load() }
  }
}
