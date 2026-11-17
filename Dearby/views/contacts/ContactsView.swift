import SwiftUI

/// 연락처 탭의 루트(계약 02 "QR 교환", 05 "명함"): 받은 명함(연락처함)을 최근에 만난 순으로 보인다.
/// QR 탭에서 받았거나 `받은 명함 보기`를 누르면 이 탭으로 와서 그 상세를 연다(`AppRouter.receivedRequest`).
/// 웹에서 받아 둔 명함을 옮기는 중 · 옮긴 뒤의 알림도 여기서 보인다.
/// * 로그아웃 상태면 로그인, 프로필이 아직 없으면 프로필 만들기, 불러오지 못했으면 다시 불러오기를 보인다(내 프로필 탭과 같다)
struct ContactsView: View {
  @Environment(AppRouter.self) private var router
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(CardsStore.self) private var cards
  @Environment(ReceivedCardsStore.self) private var received
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openCreateProfile) private var openCreateProfile
  @Environment(\.claimNotice) private var claimNotice

  @State private var path: [CardsRoute] = []
  /// 방금 받은 명함(상세가 받는 동안 먼저 보인다)
  @State private var exchanged: ReceivedCard?
  @State private var toast: ToastMessage?

  var body: some View {
    NavigationStack(path: $path) {
      Group {
        if session.userID == nil {
          ContentUnavailableView {
            Label("로그인이 필요해요", systemImage: "person.2")
          } actions: {
            Button("로그인") { openLogin() }
              .buttonStyle(.dearby())
          }
        } else {
          switch profile.status {
          case .loaded:
            list
          case .missing:
            ContentUnavailableView {
              Label("아직 프로필이 없어요", systemImage: "person.crop.circle")
            } description: {
              Text("프로필을 만들면 명함을 주고받을 수 있어요")
            } actions: {
              Button("프로필 만들기") { openCreateProfile() }
                .buttonStyle(.dearby())
            }
          case .failed:
            ContentUnavailableView {
              Label("프로필을 불러오지 못했어요", systemImage: "person.crop.circle")
            } actions: {
              Button("다시 불러오기") { Task { await profile.load() } }
                .buttonStyle(.dearby())
            }
          case .unknown, .loading:
            ProgressView()
          }
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("연락처")
      .dearbyTabBarInset()
      .dearbyToast($toast)
      .dearbyCardDestinations(exchanged: exchanged)
    }
    .onChange(of: session.userID) {
      path = []
      exchanged = nil
    }
    // QR 탭에서 받았거나 "받은 명함 보기": 탭의 첫 화면에서 그 상세를 연다
    .onChange(of: router.receivedRequest, initial: true) { _, request in
      guard let request else { return }
      router.receivedRequest = nil
      exchanged = request.exchanged
      path = [.received(request.cardID)]
    }
    // 웹에서 받아 둔 명함을 옮기는 중 · 옮긴 뒤: 탭의 첫 화면에서 알리고, 끝나면 받은 명함 목록을 새로 읽는다
    .onChange(of: claimNotice, initial: true) { _, notice in
      guard let notice else { return }
      path = []
      if let text = notice.text { toast = ToastMessage(text) }
      if notice.isFinished { Task { await received.load(using: session) } }
    }
    // 로그인 · 계정 바뀜, 프로필을 방금 만들었을 때, 그리고 안쪽 화면에서 돌아올 때 다시 받는다(보이던 목록은 그대로 둔다)
    .task(id: "\(session.userID ?? "")|\(profile.status.isLoaded)") {
      guard profile.status.isLoaded else { return }
      await received.load(using: session)
    }
  }

  // MARK: 목록

  /// 받은 명함(연락처함): 처음 만난 때가 최근인 순(서버 순서)
  private var list: some View {
    List {
      Group {
        DearbySectionTitleRow(title: "받은 명함", sub: "최근에 만난 순")
        Section {
          switch received.status {
          case .loaded where received.items.isEmpty:
            DearbyEmptyLine(
              text: "아직 받은 명함이 없어요", systemImage: "person.crop.rectangle.stack")
          case .loaded:
            ForEach(received.items) { card in
              NavigationLink(value: CardsRoute.received(card.id)) {
                ReceivedCardRow(card: card)
              }
              .listRowInsets(.dearbyRow)
            }
          case .failed:
            DearbyFailureRow(
              message: received.failureMessage ?? "", retryTitle: "다시 불러오기", centered: true
            ) {
              Task { await received.load(using: session) }
            }
          case .idle, .loading:
            ProgressView()
              .frame(maxWidth: .infinity)
              .listRowSeparator(.hidden)
              .accessibilityLabel("받은 명함을 불러오는 중")
          }
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .refreshable {
      async let cardsLoaded: Void = cards.load()
      await received.load(using: session)
      _ = await cardsLoaded
    }
  }
}

/// 받은 명함 한 줄: 사진 원 · 닉네임(받았으면 실명) · 소속 · 만난 날짜와 활동
struct ReceivedCardRow: View {
  let card: ReceivedCard

  var body: some View {
    HStack(spacing: 12) {
      DearbyAvatar(
        name: card.profile.name, imageURL: URL.web(card.profile.imageUrl), diameter: 44,
        style: .headline)
      VStack(alignment: .leading, spacing: 2) {
        let name = Text(card.profile.name)
          .font(.dearby(.innerTitle)).foregroundStyle(Color(.textPrimary))
        let realName = Text(card.profile.realName.map { "  \($0)" } ?? "")
          .font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
        Text("\(name)\(realName)")
          .lineLimit(1)
        if let job = ProfileJobText.summary(for: card.profile) {
          Text(job)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(1)
        }
        if card.givenCard != nil {
          // 내 명함을 준 사람이다
          DearbyBadge("명함 줌", kind: .muted, systemImage: "checkmark")
        }
        Text(ReceivedCardLabels.metLine(card))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(2)
      }
    }
    .padding(.vertical, 2)
    .accessibilityElement(children: .combine)
  }
}

#Preview("받은 명함 줄") {
  List {
    ForEach(ReceivedCard.samples) { ReceivedCardRow(card: $0) }
      .dearbyRowSurface()
  }
  .listStyle(.plain)
  .scrollContentBackground(.hidden)
  .background(Color(.screenBackground))
}

#Preview("로그아웃") {
  let session = SessionStore()
  ContactsView()
    .environment(AppRouter())
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(CardsStore(session: session))
    .environment(ReceivedCardsStore())
}
