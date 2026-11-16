import SwiftUI

/// 건넨 명함(내 명함 화면의 `건넨 명함`, 서버 card-exchange.md "건넨 명함", 계약 05 "명함"): 내 명함을 건넨 사람마다 한 줄.
/// 줄은 받은 사람(게스트면 `가입하지 않은 사람`) · 지금 건넨 명함 이름(거뒀으면 `거뒀어요`) · 만난 곳과 날짜이고,
/// 오른쪽 `…` 메뉴에서 다른 명함으로 바꾸거나(`PATCH /v1/given-cards/{id}`) 거둔다(`DELETE`, 확인 뒤). 바꾸거나 거둬도 상대에게 알리지 않는다
struct GivenCardsView: View {
  @Environment(SessionStore.self) private var session
  @Environment(CardsStore.self) private var cards
  @State private var store = GivenCardsStore()
  @State private var withdrawing: GivenCard?
  @State private var toast: ToastMessage?

  var body: some View {
    content
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("건넨 명함")
      .toolbarVisibility(.hidden, for: .tabBar)
      .dearbyToast($toast)
      .task {
        async let mine: Void = cards.load()
        await store.load(using: session)
        await mine
      }
      .confirmationDialog(
        "명함을 거둘까요?",
        isPresented: Binding(get: { withdrawing != nil }, set: { if !$0 { withdrawing = nil } }),
        titleVisibility: .visible, presenting: withdrawing
      ) { card in
        Button("거두기", role: .destructive) { Task { await withdraw(card) } }
      } message: { card in
        Text("\(name(card))님 화면에서 내 명함의 항목이 사라져요. 상대에게 알리지는 않아요")
      }
  }

  @ViewBuilder
  private var content: some View {
    switch store.status {
    case .loading:
      ProgressView()
    case .failed(let message):
      ContentUnavailableView {
        Label("건넨 명함을 불러오지 못했어요", systemImage: "person.crop.rectangle")
      } description: {
        Text(message)
      } actions: {
        Button("다시 불러오기") { Task { await store.load(using: session) } }
          .buttonStyle(.dearby())
      }
    case .loaded where store.items.isEmpty:
      ContentUnavailableView(
        "아직 건넨 명함이 없어요", systemImage: "person.crop.rectangle",
        description: Text("QR로 명함을 건네면 여기에 남아요"))
    case .loaded:
      List {
        Section {
          ForEach(store.items) { row($0) }
        } footer: {
          DearbyListCaption("바꾸거나 거둬도 상대에게 알리지 않아요. 덜 담긴 명함으로 바꾸면 빠진 항목이 상대 화면에서 사라져요")
        }
        .dearbyRowSurface()
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
    }
  }

  private func row(_ given: GivenCard) -> some View {
    let cardName = cardList.first { $0.id == given.cardId }?.name
    let meta = ActivityTimelineLabels.join([
      given.activity?.title,
      CalendarDay.today(now: given.givenAt).text(.parenthesized, today: .today()),
    ])
    return HStack(spacing: 12) {
      DearbyAvatar(
        name: name(given), imageURL: URL.web(given.receiver?.imageUrl), diameter: 44,
        style: .headline)
      VStack(alignment: .leading, spacing: 2) {
        Text(name(given))
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        Text(given.cardId == nil ? "거뒀어요" : "건넨 명함 · \(cardName ?? "내 명함")")
          .dearbyText(.caption)
          .foregroundStyle(Color(given.cardId == nil ? .textSecondary : .mintForeground))
        if !meta.isEmpty {
          Text(meta).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
      Menu {
        Section("건넬 명함") {
          ForEach(cardList) { card in
            Button {
              Task { await change(given, to: card) }
            } label: {
              if card.id == given.cardId {
                Label(card.name, systemImage: "checkmark")
              } else {
                Text(card.name)
              }
            }
            .disabled(card.id == given.cardId)
          }
        }
        if given.cardId != nil {
          Button("거두기", systemImage: "arrow.uturn.backward", role: .destructive) {
            withdrawing = given
          }
        }
      } label: {
        Image(systemName: "ellipsis")
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .disabled(store.busyID == given.id)
      .accessibilityLabel("\(name(given))에게 건넨 명함 바꾸기")
    }
    .listRowInsets(.dearbyRow)
  }

  private var cardList: [ProfileCard] {
    if case .loaded(let list) = cards.status { return list }
    return []
  }

  private func name(_ given: GivenCard) -> String {
    given.receiver?.name ?? "가입하지 않은 사람"
  }

  private func change(_ given: GivenCard, to card: ProfileCard) async {
    do {
      try await store.change(given.id, to: card.id, using: session)
      toast = ToastMessage("\(name(given))님에게 \(card.name) 명함을 건넸어요")
    } catch {
      toast = ToastMessage(GivenCardsStore.failureMessage(for: error))
    }
  }

  private func withdraw(_ given: GivenCard) async {
    do {
      try await store.withdraw(given.id, using: session)
      toast = ToastMessage("명함을 거뒀어요")
    } catch {
      toast = ToastMessage(GivenCardsStore.failureMessage(for: error))
    }
  }
}
