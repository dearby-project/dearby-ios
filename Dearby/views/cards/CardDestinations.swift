import SwiftUI

/// QR · 연락처 · 내 프로필 탭 안에서 가는 명함 화면
enum CardsRoute: Hashable {
  /// 받은 명함 상세(건넨 기록의 id)
  case received(String)
  case myCards
  /// 건넨 명함 목록
  case givenCards
  case editCard(ProfileCard)
  case newCard
}

extension View {
  /// 명함 화면(`CardsRoute`)으로 가는 길을 단다. 받은 명함 목록은 앱에 하나인 `ReceivedCardsStore`를 쓴다.
  /// `exchanged`는 방금 받은 명함이다(상세가 받는 동안 먼저 보이고 받았다고 알린다)
  func dearbyCardDestinations(exchanged: ReceivedCard? = nil) -> some View {
    modifier(CardDestinations(exchanged: exchanged))
  }
}

private struct CardDestinations: ViewModifier {
  let exchanged: ReceivedCard?
  @Environment(ReceivedCardsStore.self) private var received

  func body(content: Content) -> some View {
    content.navigationDestination(for: CardsRoute.self) { route in
      switch route {
      case .received(let id):
        ReceivedCardDetailView(
          id: id,
          initial: exchanged?.id == id ? exchanged : received.items.first { $0.id == id },
          store: received, announcesReceipt: exchanged?.id == id)
      case .myCards:
        MyCardsView()
      case .givenCards:
        GivenCardsView()
      case .editCard(let card):
        CardEditView(original: card)
      case .newCard:
        CardEditView(original: nil)
      }
    }
  }
}
