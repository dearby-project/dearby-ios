import SwiftUI

/// 참가자 목록으로 가는 값(활동 상세의 `참가자` 줄)
struct ParticipantListDestination: Hashable {
  let activityID: String
  /// 바깥 신청 활동이라 참가가 본인 기록이다(켜는 화면과 목록에 "본인이 기록함"을 알린다, 계약 D-24)
  var selfRecorded = false
}

/// 참가자 목록(계약 02 "참가자 목록에서 공유", 05 "명함 건네기", 서버 contact-share.md). 같은 활동의 확정된 참가자 가운데
/// 목록에 나 보이기를 켠 사람끼리 본다. 맨 위는 내 공개 상태 스위치, 아래는 사람마다 머리 줄(사진 · 닉네임 · 공개 프로필 요약 ·
/// 받은 명함 배지, 누르면 받은 명함 상세나 공개 프로필)과 `명함 주기` 칸(`GiveCardPanel`, 받은 명함 상세의 `나도 명함 주기`와 같은 칸).
/// 처음 들어왔는데 꺼져 있으면 켤지 한 번 묻는다(기본은 꺼짐). 끄거나 신청을 취소하면 그 즉시 목록에서 빠진다.
/// 머리 줄 오른쪽 ⋯ 메뉴는 `차단하기`이고, 차단하면 서로의 목록에서 빠지므로 그 줄을 바로 뺀다(서버 block.md)
struct ParticipantListView: View {
  let destination: ParticipantListDestination

  @Environment(SessionStore.self) private var session
  @Environment(CardsStore.self) private var cards
  @Environment(ReceivedCardsStore.self) private var received
  @Environment(BlocksStore.self) private var blocks
  @State private var store: ContactListStore
  @State private var isConfirmingOn = false
  @State private var picking: ContactListItem?
  @State private var withdrawing: ContactListItem?
  @State private var toast: ToastMessage?
  @State private var opened: ContactListItem?
  @State private var blocking: BlockTarget?
  @State private var reporting: BlockTarget?

  init(destination: ParticipantListDestination) {
    self.destination = destination
    _store = State(initialValue: ContactListStore(activityID: destination.activityID))
  }

  var body: some View {
    List {
      Group {
        if let mine = store.mine, mine.enabled, mine.participant {
          switchSection(mine)
        }
        content
      }
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .dearbyText(.body)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("참가자")
    .toolbarVisibility(.hidden, for: .tabBar)
    .navigationDestination(item: $opened) { item in
      if let id = item.receivedCardId {
        ReceivedCardDetailView(
          id: id, initial: received.items.first { $0.id == id }, store: received)
      } else {
        PublicProfileView(handle: item.handle)
      }
    }
    .blockConfirmation($blocking, reporting: $reporting, toast: $toast) {
      store.removeBlocked($0.handle)
    }
    .dearbyToast($toast)
    .refreshable { await store.load(using: session) }
    .task {
      async let mine: Void = cards.load()
      await store.load(using: session)
      await mine
      askOnceIfOff()
    }
    .onChange(of: store.notice) { _, notice in
      guard let notice else { return }
      store.notice = nil
      toast = ToastMessage(notice)
    }
    .alert("목록에 나를 보일까요?", isPresented: $isConfirmingOn) {
      Button("나중에", role: .cancel) { Task { await store.markAsked(using: session) } }
      Button("보이기") { setShown(true) }
    } message: {
      Text(Self.turnOnMessage(selfRecorded: destination.selfRecorded))
    }
    .confirmationDialog(
      "건넨 명함을 거둘까요?",
      isPresented: Binding(get: { withdrawing != nil }, set: { if !$0 { withdrawing = nil } }),
      titleVisibility: .visible, presenting: withdrawing
    ) { item in
      Button("거두기", role: .destructive) {
        Task { await report(store.withdraw(from: item, using: session)) }
      }
    } message: { item in
      Text("거두면 \(item.name)님에게는 공개 프로필만 보여요. 이미 본 내용은 되돌릴 수 없어요")
    }
    .sheet(item: $picking) { item in
      CardPickerSheet(
        selectedID: givenCardID(item) ?? (store.chosen[item.handle] ?? store.suggested)?.id,
        onPick: { card in Task { await report(store.choose(card, for: item, using: session)) } },
        title: "줄 명함")
    }
  }

  // MARK: 내 공개 상태

  /// 맨 위 스위치: 켜면 묻고(사본이 남을 수 있다는 안내), 끄면 바로 끈다. 닫힌 뒤에는 끄기만 된다
  private func switchSection(_ mine: MyContactShare) -> some View {
    Section {
      Toggle(isOn: shownBinding) {
        VStack(alignment: .leading, spacing: 2) {
          Text("목록에 나 보이기")
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
          Text(mine.shown ? "목록을 켠 참가자와 호스트에게 내 닉네임과 사진이 보여요" : "꺼져 있어요. 켜야 다른 참가자도 볼 수 있어요")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
      }
      .tint(Color(.tealFill))
      .disabled(store.isSwitching || (mine.closed && !mine.shown))
      .listRowInsets(.dearbyRow)
    } footer: {
      DearbyListCaption(Self.footer(mine, selfRecorded: destination.selfRecorded))
    }
  }

  private var shownBinding: Binding<Bool> {
    Binding(
      get: { store.mine?.shown ?? false },
      set: { shown in
        if shown { isConfirmingOn = true } else { setShown(false) }
      })
  }

  private func setShown(_ shown: Bool) {
    Task {
      if let message = await store.setShown(shown, using: session) {
        toast = ToastMessage(message)
      } else if store.mine?.shown == shown {
        toast = ToastMessage(shown ? "목록에 내가 보여요" : "목록에서 나를 뺐어요")
      }
    }
  }

  /// 처음 들어왔는데 꺼져 있으면 한 번 묻는다(물었는지는 서버가 기억한다: 켜기 · 끄기 · "나중에"가 남긴다. 거절하면 스위치로 켠다)
  private func askOnceIfOff() {
    guard let mine = store.mine else { return }
    #if DEBUG
      if DebugFixtures.isOn, mine.enabled, mine.participant, !mine.closed, !mine.shown {
        isConfirmingOn = true
        return
      }
    #endif
    if mine.shouldAsk { isConfirmingOn = true }
  }

  // MARK: 목록

  @ViewBuilder
  private var content: some View {
    switch store.list {
    case .loading:
      Section {
        ProgressView()
          .frame(maxWidth: .infinity, minHeight: 120)
          .listRowSeparator(.hidden)
          .accessibilityLabel("불러오는 중")
      }
    case .loaded(let items) where items.isEmpty:
      emptyRow("아직 목록을 켠 다른 참가자가 없어요", detail: "다른 참가자가 목록에 나 보이기를 켜면 여기에 보여요")
    case .loaded(let items):
      Section {
        Text("참가자 \(items.count)명 · 서로 켠 사람끼리만 봐요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .listRowInsets(.dearbyRow)
          .listRowSeparator(.hidden)
      }
      ForEach(items) { item in
        Section {
          personRow(item)
          giveRow(item)
        }
      }
    case .off:
      emptyRow(
        "목록에 나 보이기를 켜면 참가자를 볼 수 있어요",
        detail: "서로 켠 사람끼리만 목록을 봐요. 명함은 내가 고른 사람에게만 나가요")
    case .closed:
      emptyRow("참가자 목록이 닫혔어요", detail: "활동이 끝나고 30일이 지나면 목록을 닫아요. 이미 주고받은 명함은 연락처에 그대로 있어요")
    case .disabled:
      emptyRow("호스트가 연락처 공유를 껐어요", detail: "다시 켜면 켜 둔 상태 그대로 보여요")
    case .notParticipant:
      emptyRow("참여가 확정된 사람만 쓸 수 있어요", detail: "신청을 취소했거나 아직 확정되지 않았어요")
    case .failed(let message):
      Section {
        DearbyFailureRow(message: message) { Task { await store.load(using: session) } }
      }
    }
  }

  private func emptyRow(_ title: String, detail: String) -> some View {
    Section {
      VStack(spacing: 6) {
        Text(title)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        Text(detail)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity)
      .padding(.vertical, 32)
      .listRowSeparator(.hidden)
      .accessibilityElement(children: .combine)
    }
  }

  /// 머리 줄: 누르면 받은 명함이 있으면 받은 명함 상세, 없으면 공개 프로필로 간다. 오른쪽 ⋯는 차단하기 메뉴다.
  /// 줄 안에 누르는 곳이 둘이라 `NavigationLink` 대신 자기만 눌리는 버튼 둘(`.borderless`)과 `navigationDestination`을 쓴다
  private func personRow(_ item: ContactListItem) -> some View {
    HStack(alignment: .top, spacing: 4) {
      Button {
        opened = item
      } label: {
        // 버튼 라벨은 여러 줄 글을 가운데로 맞추므로 앞쪽으로 되돌린다
        ParticipantRowLabel(item: item, summary: item.summary)
          .multilineTextAlignment(.leading)
          .contentShape(.rect)
      }
      Menu {
        BlockMenuButton(
          target: BlockTarget(handle: item.handle, name: item.name),
          isBlocked: blocks.isBlocked(item.handle),
          onReport: { reporting = $0 }, onBlock: { blocking = $0 },
          onUnblock: { blocks.unblock($0, using: session, toast: $toast) })
      } label: {
        Image(systemName: "ellipsis")
          .font(.body.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .accessibilityLabel("\(item.name)님 더 보기")
      .disabled(blocks.busyHandle != nil)
    }
    .buttonStyle(.borderless)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden, edges: .bottom)
  }

  private func giveRow(_ item: ContactListItem) -> some View {
    let name = store.cardName(for: item)
    let phase: GiveCardPhase =
      if item.givenCardId != nil {
        .given(cardName: name)
      } else if cards.status == .loaded([]) {
        .noCards
      } else {
        .ready(cardName: name)
      }
    return GiveCardPanel(
      phase: phase, recipientName: item.name, giveTitle: "명함 주기",
      canChangeCard: cards.cards.count > 1, isWorking: store.busyHandle == item.handle,
      onGive: { Task { await report(store.give(to: item, using: session)) } },
      onPickCard: { picking = item },
      onWithdraw: { withdrawing = item }
    ) {
      NavigationLink {
        CardEditView(original: nil)
      } label: {
        Text("명함 만들기")
      }
    }
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden, edges: .top)
  }

  /// 지금 건넨 명함(고르기 시트의 체크). 목록은 이름만 주므로 내 명함에서 이름으로 찾는다
  private func givenCardID(_ item: ContactListItem) -> String? {
    guard item.givenCardId != nil, let name = item.givenCardName else { return nil }
    return cards.cards.first { $0.name == name }?.id
  }

  private func report(_ message: String?) {
    if let message { toast = ToastMessage(message) }
  }

  // MARK: 문구

  /// 켤 때 알리는 것(계약 "켤 때 이 사실을 알립니다", 서버 contact-share.md "내 공유 상태")
  static func turnOnMessage(selfRecorded: Bool) -> String {
    var lines = [
      "같은 활동에서 목록을 켠 참가자와 호스트에게 내 닉네임과 사진이 보여요. 서로 켠 사람끼리만 목록을 봐요.",
      "끄면 바로 목록에서 빠져요. 이미 상대가 받아 간 명함은 거둘 수 있지만 사본이 남을 수 있어요.",
    ]
    if selfRecorded {
      lines.append("이 활동은 참가자가 직접 기록해요. 목록에 \"본인이 기록함\"이 함께 보여요.")
    }
    return lines.joined(separator: "\n\n")
  }

  private static func footer(_ mine: MyContactShare, selfRecorded: Bool) -> String {
    var parts: [String] = []
    if mine.closed {
      parts.append("목록이 닫혔어요. 끄기만 할 수 있어요")
    } else if let day = mine.closesOn {
      parts.append("\(day.text(.parenthesized, today: .today()))부터 목록이 닫혀요")
    }
    if selfRecorded { parts.append("참가는 본인이 기록한 것이라 목록에 본인이 기록함으로 보여요") }
    return parts.joined(separator: " · ")
  }
}

/// 참가자 한 사람의 머리: 사진 · 닉네임 · @핸들 · 공개 프로필 요약 · 배지(받은 명함 · 본인이 기록함)
struct ParticipantRowLabel: View {
  let item: ContactListItem
  let summary: String?

  var body: some View {
    HStack(spacing: 12) {
      DearbyAvatar(
        name: item.name, imageURL: URL.web(item.imageUrl), diameter: 44, style: .headline)
      VStack(alignment: .leading, spacing: 2) {
        Text(item.name)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
        Text("@\(item.handle)")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
        if let summary {
          Text(summary)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(2)
        }
        if item.receivedCardId != nil || item.selfRecorded {
          HStack(spacing: 6) {
            if item.receivedCardId != nil { DearbyBadge("받은 명함", kind: .mint) }
            if item.selfRecorded { DearbyBadge("본인이 기록함", kind: .muted) }
          }
          .padding(.top, 2)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint(item.receivedCardId != nil ? "받은 명함을 열어요" : "공개 프로필을 열어요")
  }
}
