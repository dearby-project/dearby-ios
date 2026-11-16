import SwiftUI

/// 명함 탭 안에서 가는 화면
enum CardsRoute: Hashable {
  /// 받은 명함 상세(건넨 기록의 id)
  case received(String)
  case myCards
  case editCard(ProfileCard)
  case newCard
}

/// 명함 탭의 루트(계약 02 "QR 교환", 05 "명함"): 탭을 열면 내 QR이 먼저 나오고 그 아래에 받은 명함(연락처함)이 이어진다.
/// 맨 위 분할 전환으로 `내 QR | 찍기`를 바꾸고, 우상단 `내 명함`은 명함 관리로 간다.
/// * 코드는 QR이 보이는 동안에만 만든다: 이 탭이 골라져 있고, 탭의 첫 화면이고, `내 QR`이고, 앱이 앞에 있을 때. 그 밖에는 안 쓴 코드를 끈다
/// * QR이 보이는 동안 화면 밝기를 올리고 보이지 않게 되면 되돌린다
/// * 로그아웃 상태면 로그인, 프로필이 아직 없으면 프로필 만들기, 불러오지 못했으면 다시 불러오기를 보인다(내 프로필 탭과 같다)
struct CardsView: View {
  /// 탭 막대에서 이 탭이 골라져 있다
  var isSelected = true

  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(CardsStore.self) private var cards
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openCreateProfile) private var openCreateProfile
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.qrExchangeRequest) private var qrExchangeRequest
  @Environment(\.incomingExchange) private var incomingExchange
  @Environment(\.consumeIncomingExchange) private var consumeIncomingExchange
  @Environment(\.claimNotice) private var claimNotice

  @State private var path: [CardsRoute] = []
  #if DEBUG
    @State private var mode = DebugFixtures.value("MODE") == "scan" ? Mode.scan : Mode.mine
  #else
    @State private var mode = Mode.mine
  #endif
  @State private var qr = MyQRModel()
  @State private var scan = ScanModel()
  @State private var received = ReceivedCardsStore()
  @State private var sheet: CardsSheet?
  @State private var isZoomed = false
  /// 방금 교환해 받은 명함(상세가 받는 동안 먼저 보인다)
  @State private var exchanged: ReceivedCard?
  @State private var toast: ToastMessage?

  private enum Mode: String, CaseIterable {
    case mine = "내 QR"
    case scan = "찍기"
  }

  private enum CardsSheet: String, Identifiable {
    case qrCard, activity

    var id: String { rawValue }
  }

  /// QR을 보여 주고 있다(코드를 만들고 밝기를 올린다)
  private var isQRVisible: Bool {
    isSelected && path.isEmpty && mode == .mine
      && scenePhase == .active && session.userID != nil && profile.status.isLoaded
  }

  var body: some View {
    NavigationStack(path: $path) {
      Group {
        if session.userID == nil {
          ContentUnavailableView {
            Label("로그인이 필요해요", systemImage: "person.crop.rectangle")
          } actions: {
            Button("로그인") { openLogin() }
              .buttonStyle(.dearby())
          }
        } else {
          switch profile.status {
          case .loaded(let me):
            list(me)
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
      .dearbyLeadingTitle("명함")
      .dearbyToast($toast)
      .toolbar {
        if session.userID != nil, profile.status.isLoaded {
          ToolbarItem(placement: .topBarTrailing) {
            NavigationLink(value: CardsRoute.myCards) {
              Text("내 명함")
            }
          }
        }
      }
      .navigationDestination(for: CardsRoute.self) { destination($0) }
    }
    .sheet(item: $sheet) { sheetContent($0) }
    // 코드를 읽었거나 링크로 받았다: 바로 받고 받은 명함 상세로 간다(실패는 토스트와 카메라 아래 글이 알린다)
    .onChange(of: scan.pending) { _, pending in
      guard pending != nil else { return }
      Task {
        guard let card = await scan.receive(using: session) else { return }
        received.apply(card)
        exchanged = card
        path = [.received(card.id)]
      }
    }
    .fullScreenCover(isPresented: $isZoomed) {
      QRZoomView(model: qr, onRefresh: { qr.refresh(using: session) })
    }
    .onChange(of: isQRVisible, initial: true) { _, visible in
      if visible {
        qr.onRedeemed = {
          Task {
            await received.load(using: session)
            qr.noteReceived(received.items)
          }
        }
        qr.appear(using: session)
        ScreenBrightness.shared.boost()
      } else {
        qr.disappear(using: session)
        ScreenBrightness.shared.restore()
      }
    }
    .onChange(of: session.userID) {
      path = []
      sheet = nil
      isZoomed = false
      mode = .mine
      qr.reset()
      scan.reset()
    }
    // 홈의 빠른 단추 · 앱 아이콘 바로가기: 탭의 첫 화면에서 내 QR을 보인다
    .onChange(of: qrExchangeRequest) {
      path = []
      sheet = nil
      mode = .mine
    }
    // 링크로 받은 교환 코드: 로그인했고 프로필이 있을 때 확인 시트를 띄운다(그 전에는 로그인 · 프로필 만들기가 먼저다)
    .onChange(of: incomingKey, initial: true) { receiveIncomingExchange() }
    // 웹에서 받아 둔 명함을 옮기는 중 · 옮긴 뒤: 탭의 첫 화면에서 알리고, 끝나면 받은 명함 목록을 새로 읽는다
    .onChange(of: claimNotice, initial: true) { _, notice in
      guard let notice else { return }
      path = []
      if let text = notice.text { toast = ToastMessage(text) }
      if notice.isFinished { Task { await received.load(using: session) } }
    }
    .onChange(of: cards.cards) { _, list in
      qr.sync(with: list)
    }
    // 로그인 · 계정 바뀜, 프로필을 방금 만들었을 때, 그리고 안쪽 화면에서 돌아올 때 다시 받는다(보이던 목록은 그대로 둔다)
    .task(id: "\(session.userID ?? "")|\(profile.status.isLoaded)") {
      guard profile.status.isLoaded else { return }
      await received.load(using: session)
    }
  }

  /// 받은 코드와, 그것을 받을 수 있는 상태(로그인 · 프로필)가 바뀔 때마다 다시 본다
  private var incomingKey: String {
    "\(incomingExchange?.id.uuidString ?? "")|\(session.userID ?? "")|\(profile.status.isLoaded)"
  }

  private func receiveIncomingExchange() {
    guard let incoming = incomingExchange, session.userID != nil, profile.status.isLoaded else {
      return
    }
    consumeIncomingExchange()
    path = []
    sheet = nil
    isZoomed = false
    scan.receive(code: incoming.code)
  }

  // MARK: 목록

  private func list(_ me: MyProfile) -> some View {
    @Bindable var scan = scan
    return List {
      Group {
        Section {
          Picker("보기", selection: $mode) {
            ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
          }
          .pickerStyle(.segmented)
        }
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)

        Section {
          switch mode {
          case .mine:
            MyQRPanel(
              model: qr, name: me.name, handle: me.handle,
              onPickCard: { sheet = .qrCard },
              onPickActivity: { sheet = .activity },
              onRefresh: { qr.refresh(using: session) },
              onZoom: { isZoomed = true },
              onOpenReceived: { path.append(.received($0)) },
              onWithdraw: {
                Task {
                  if let message = await qr.withdraw(using: session) {
                    toast = ToastMessage(message)
                  }
                }
              })
          case .scan:
            ScanPanel(model: scan, isActive: isSelected && path.isEmpty)
          }
        }
        .listRowInsets(.dearbyRow)
        .listRowSeparator(.hidden)

        receivedSections
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .dearbyToast($scan.toast)
    .refreshable {
      async let cardsLoaded: Void = cards.load()
      await received.load(using: session)
      _ = await cardsLoaded
    }
  }

  /// 받은 명함(연락처함): 처음 만난 때가 최근인 순(서버 순서)
  @ViewBuilder
  private var receivedSections: some View {
    DearbySectionTitleRow(title: "받은 명함", sub: "최근에 만난 순")
    Section {
      switch received.status {
      case .loaded where received.items.isEmpty:
        DearbyEmptyLine(text: "아직 받은 명함이 없어요", systemImage: "person.crop.rectangle.stack")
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

  // MARK: 이동

  @ViewBuilder
  private func destination(_ route: CardsRoute) -> some View {
    switch route {
    case .received(let id):
      ReceivedCardDetailView(
        id: id,
        initial: exchanged?.id == id ? exchanged : received.items.first { $0.id == id },
        store: received, announcesReceipt: exchanged?.id == id)
    case .myCards:
      MyCardsView()
    case .editCard(let card):
      CardEditView(original: card)
    case .newCard:
      CardEditView(original: nil)
    }
  }

  @ViewBuilder
  private func sheetContent(_ sheet: CardsSheet) -> some View {
    switch sheet {
    case .qrCard:
      CardPickerSheet(
        selectedID: qr.card?.id, onPick: { qr.choose($0, using: session) },
        onManage: { path.append(.myCards) })
    case .activity:
      MetActivityPickerSheet(selectedID: qr.activity?.id) { qr.choose($0, using: session) }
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

/// QR을 화면 가득 크게 본다(QR을 누르면). 흰 바탕에 QR만 크게 두고 아무 곳이나 누르면 닫힌다. 코드는 계속 바뀐다
private struct QRZoomView: View {
  let model: MyQRModel
  let onRefresh: () -> Void
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    Button {
      dismiss()
    } label: {
      VStack(spacing: 20) {
        DearbyQRCode(image: model.image)
          .overlay {
            if model.image == nil { ProgressView().tint(.black) }
          }
          .frame(maxWidth: 480)
        Text(caption)
          .dearbyText(.body)
          .foregroundStyle(.black.opacity(0.6))
          .multilineTextAlignment(.center)
      }
      .padding(24)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(Color.white)
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .ignoresSafeArea()
    .accessibilityLabel("내 QR")
    .accessibilityHint("누르면 닫혀요")
  }

  private var caption: String {
    if case .failed(let message) = model.phase { return "\(message). 닫고 새로 고침해 주세요" }
    return "누르면 닫혀요"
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
  CardsView()
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(ProjectsStore(session: session))
    .environment(CardsStore(session: session))
}
