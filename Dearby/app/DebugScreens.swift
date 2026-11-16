#if DEBUG
  import SwiftUI

  /// 가짜 상태(`DebugFixtures`)로 안쪽 화면 하나를 바로 띄운다: `DEARBY_FIXTURE_SCREEN=<이름>`.
  /// 시뮬레이터에서 누르지 않고 화면을 캡처하려는 것이고 Debug 빌드에만 들어간다
  enum DebugScreen: String {
    case received, receivedBare, receivedLong
    case myCards, editCard, newCard
    case profileEdit, settings
    case openActivities
    /// 모집 예정인 활동의 상세(열리면 알림). `DEARBY_FIXTURE_ALERT=on`이면 알림을 건 모습
    case activityUpcoming
    case activityOpen
    case cardPicker, activityPicker, memo, confirm, confirmFailed
  }

  struct DebugScreenView: View {
    let screen: DebugScreen

    @Environment(SessionStore.self) private var session
    @Environment(MyProfileStore.self) private var profile
    @Environment(CardsStore.self) private var cards
    @State private var received = ReceivedCardsStore()
    @AppStorage(ThemeMode.storageKey) private var themeMode = ThemeMode.system

    private var receivedList: [ReceivedCard] {
      DebugFixtures.decode(DebugFixtures.receivedCards, as: ReceivedCardList.self).items
    }

    private var cardList: [ProfileCard] {
      DebugFixtures.decode(DebugFixtures.cards, as: ProfileCardList.self).items
    }

    var body: some View {
      content
        .font(.dearby(.bodyLarge))
        .preferredColorScheme(themeMode.colorScheme)
        .task {
          await profile.load()
          await cards.load()
        }
    }

    @ViewBuilder
    private var content: some View {
      switch screen {
      case .received: detail(receivedList[0])
      case .receivedBare: detail(receivedList[1])
      case .receivedLong: detail(receivedList[2])
      case .myCards: NavigationStack { MyCardsView() }
      case .editCard: NavigationStack { CardEditView(original: cardList[1]) }
      case .newCard: NavigationStack { CardEditView(original: nil) }
      case .profileEdit: NavigationStack { ProfileEditView() }
      case .settings: NavigationStack { SettingsView() }
      case .activityUpcoming: activityDetail(index: 4)
      case .activityOpen: activityDetail(index: 0)
      case .openActivities: NavigationStack { OpenActivitiesView().dearbyDetailDestinations() }
      case .cardPicker:
        CardPickerSheet(selectedID: cardList[0].id, onPick: { _ in }, onManage: {})
      case .activityPicker:
        MetActivityPickerSheet(selectedID: nil) { _ in }
      case .memo:
        ReceivedCardMemoSheet(original: receivedList[0].memo) { _ in nil }
      case .confirm:
        ExchangeConfirmSheet(
          model: ScanModel(card: cardList[1], pending: ScannedCode(code: "fixture"))
        ) { _ in }
      case .confirmFailed:
        ExchangeConfirmSheet(
          model: ScanModel(
            card: cardList[0], pending: ScannedCode(code: "fixture"),
            errorMessage: "쓸 수 없는 QR이에요. 상대 화면의 새 QR을 다시 찍어 주세요")
        ) { _ in }
      }
    }

    private func activityDetail(index: Int) -> some View {
      let lines = DebugFixtures.decode(DebugFixtures.discoverLines, as: DiscoverPage.self).items
      return NavigationStack {
        ActivityDetailView(destination: ActivityDestination(lines[index].activity))
      }
    }

    private func detail(_ card: ReceivedCard) -> some View {
      NavigationStack {
        ReceivedCardDetailView(id: card.id, initial: card, store: received)
      }
    }
  }
#endif
