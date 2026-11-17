import SwiftUI

/// QR 탭의 루트(계약 02 "QR 교환"): 탭을 열면 내 QR이 먼저 나온다. 맨 위 분할 전환으로 `내 QR | 찍기`를 바꾸고,
/// 우상단 `내 명함`은 명함 관리로 간다. 받은 명함은 연락처 탭에 있고, 찍어서 받거나 `받은 명함 보기`를 누르면 연락처 탭의 상세로 간다.
/// * 코드는 QR이 보이는 동안에만 만든다: 이 탭이 골라져 있고, 탭의 첫 화면이고, `내 QR`이고, 앱이 앞에 있을 때. 그 밖에는 안 쓴 코드를 끈다
/// * QR이 보이는 동안 화면 밝기를 올리고 보이지 않게 되면 되돌린다
/// * 로그아웃 상태면 로그인, 프로필이 아직 없으면 프로필 만들기, 불러오지 못했으면 다시 불러오기를 보인다(내 프로필 탭과 같다)
struct QRView: View {
  /// 탭 막대에서 이 탭이 골라져 있다
  var isSelected = true

  @Environment(AppRouter.self) private var router
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(CardsStore.self) private var cards
  @Environment(ReceivedCardsStore.self) private var received
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openCreateProfile) private var openCreateProfile
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.qrExchangeRequest) private var qrExchangeRequest
  @Environment(\.incomingExchange) private var incomingExchange
  @Environment(\.consumeIncomingExchange) private var consumeIncomingExchange

  @State private var path: [CardsRoute] = []
  #if DEBUG
    @State private var mode = DebugFixtures.value("MODE") == "scan" ? Mode.scan : Mode.mine
  #else
    @State private var mode = Mode.mine
  #endif
  @State private var qr = MyQRModel()
  @State private var scan = ScanModel()
  @State private var sheet: QRSheet?
  @State private var isZoomed = false
  @State private var toast: ToastMessage?

  private enum Mode: String, CaseIterable {
    case mine = "내 QR"
    case scan = "찍기"
  }

  private enum QRSheet: String, Identifiable {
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
            Label("로그인이 필요해요", systemImage: "qrcode")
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
      .dearbyLeadingTitle("QR")
      .dearbyTabBarInset()
      .dearbyToast($toast)
      .toolbar {
        if session.userID != nil, profile.status.isLoaded {
          ToolbarItem(placement: .topBarTrailing) {
            NavigationLink(value: CardsRoute.myCards) {
              DearbyToolbarLabel("내 명함")
            }
          }
          .sharedBackgroundVisibility(.hidden)
        }
      }
      .dearbyCardDestinations()
    }
    .sheet(item: $sheet) { sheetContent($0) }
    // 코드를 읽었거나 링크로 받았다: 바로 받고 연락처 탭의 받은 명함 상세로 간다(실패는 토스트와 카메라 아래 글이 알린다)
    .onChange(of: scan.pending) { _, pending in
      guard pending != nil else { return }
      Task {
        guard let card = await scan.receive(using: session) else { return }
        received.apply(card)
        router.openReceived(id: card.id, card: card)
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
    // 앱 아이콘 바로가기: 탭의 첫 화면에서 내 QR을 보인다
    .onChange(of: qrExchangeRequest) {
      path = []
      sheet = nil
      mode = .mine
    }
    // 링크로 받은 교환 코드: 로그인했고 프로필이 있을 때 바로 받는다(그 전에는 로그인 · 프로필 만들기가 먼저다)
    .onChange(of: incomingKey, initial: true) { receiveIncomingExchange() }
    .onChange(of: cards.cards) { _, list in
      qr.sync(with: list)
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

  /// 목록(`List`)이 아니라 스크롤 화면이다: 카메라 미리보기가 목록 행에 있으면 목록이 다시 그려질 때 행과 함께 다시 만들어진다
  private func list(_ me: MyProfile) -> some View {
    @Bindable var scan = scan
    return ScrollView {
      VStack(spacing: 12) {
        Picker("보기", selection: $mode) {
          ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
        }
        .pickerStyle(.segmented)

        switch mode {
        case .mine:
          MyQRPanel(
            model: qr, name: me.name, handle: me.handle,
            onPickCard: { sheet = .qrCard },
            onPickActivity: { sheet = .activity },
            onRefresh: { qr.refresh(using: session) },
            onZoom: { isZoomed = true },
            onOpenReceived: { router.openReceived(id: $0) },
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
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.vertical, 6)
    }
    .scrollContentBackground(.hidden)
    .dearbyToast($scan.toast)
    .refreshable { await cards.load() }
  }

  // MARK: 시트

  @ViewBuilder
  private func sheetContent(_ sheet: QRSheet) -> some View {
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

#Preview("로그아웃") {
  let session = SessionStore()
  QRView()
    .environment(AppRouter())
    .environment(session)
    .environment(MyProfileStore(session: session))
    .environment(ProjectsStore(session: session))
    .environment(CardsStore(session: session))
    .environment(ReceivedCardsStore())
}
