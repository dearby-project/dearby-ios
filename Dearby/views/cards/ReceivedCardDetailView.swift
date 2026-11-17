import SwiftUI

/// 받은 명함 상세(계약 05 "받은 명함에 남는 것"): 프로필 머리(사진 · 닉네임 · 핸들 · 직업 · 소개 · 메신저와 SNS 로고 줄) →
/// 만난 곳(날짜와 활동) → 메모 → 건네받은 항목(실명 · 소속 · 이메일과 전화 · 활동 기록 · 프로젝트) → 빼기.
/// * 머리는 내 프로필 · 다른 사람 프로필과 같은 `ProfileHeaderSection`이다. 메신저 · SNS · 링크는 로고를 한 번 누르면 열린다(앱이 깔려 있으면 앱으로)
/// * 이메일 · 전화 줄은 누르면 메일 쓰기 · 전화 걸기, 길게 누르면 복사다
/// * 받지 못한 항목은 없는 것처럼 보인다(빈칸이나 "비공개" 표시를 두지 않는다). 건넨 사람이 거둔 뒤에는 닉네임 · 만난 곳 · 메모와 공개 항목만 남는다
/// * 만난 곳과 메모는 받은 사람의 기록이라 여기서 고친다(메모 300자, 활동은 내가 참가한 것만)
/// * 오른쪽 위 ⋯ 메뉴에 `차단하기`(차단했으면 `차단 풀기`). 차단해도 받은 명함은 그대로 남는다(서버 block.md)
struct ReceivedCardDetailView: View {
  let store: ReceivedCardsStore

  @Environment(SessionStore.self) private var session
  @Environment(CardsStore.self) private var cards
  @Environment(BlocksStore.self) private var blocks
  @Environment(\.dismiss) private var dismiss
  @State private var model: ReceivedCardDetailModel
  @State private var sheet: DetailSheet?
  @State private var isConfirmingRemove = false
  @State private var isConfirmingWithdraw = false
  @State private var didAnnounce = false
  @State private var toast: ToastMessage?
  @State private var blocking: BlockTarget?
  @State private var reporting: BlockTarget?

  private enum DetailSheet: String, Identifiable {
    case memo, activity, card

    var id: String { rawValue }
  }

  /// 방금 찍어서 받은 명함으로 열었다: `○○님의 명함을 받았어요`를 한 번 알린다
  private let announcesReceipt: Bool

  init(
    id: String, initial: ReceivedCard?, store: ReceivedCardsStore, announcesReceipt: Bool = false
  ) {
    self.announcesReceipt = announcesReceipt
    self.store = store
    _model = State(initialValue: ReceivedCardDetailModel(id: id, initial: initial))
  }

  var body: some View {
    List {
      Group {
        switch model.status {
        case .loaded(let card):
          ReceivedCardSections(
            card: card, toast: $toast, cardToGive: model.cardToGive?.name,
            hasNoCards: cards.status == .loaded([]), canChangeCard: cards.cards.count > 1,
            isGiving: model.isWorking,
            onGive: { model.give(using: session) }, onPickCard: { sheet = .card },
            onWithdraw: { isConfirmingWithdraw = true },
            onEditMemo: { sheet = .memo }, onPickActivity: { sheet = .activity },
            onRemove: { isConfirmingRemove = true })
        case .notFound, .failed:
          EmptyView()
        case .loading:
          Section {
            ProgressView().frame(maxWidth: .infinity)
          }
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    // 줄의 글은 따로 정하지 않으면 본문 계층(15)이다(시스템 글꼴이 섞이지 않게)
    .dearbyText(.body)
    .overlay { stateOverlay }
    .background(Color(.screenBackground))
    .disabled(model.isWorking)
    .dearbyLeadingTitle("받은 명함")
    .toolbarVisibility(.hidden, for: .tabBar)
    .toolbar {
      if let card = model.card {
        ToolbarItem(placement: .topBarTrailing) {
          let target = BlockTarget(handle: card.profile.handle, name: card.profile.name)
          Menu {
            BlockMenuButton(
              target: target, isBlocked: blocks.isBlocked(target.handle),
              onReport: { reporting = $0 }, onBlock: { blocking = $0 },
              onUnblock: { blocks.unblock($0, using: session, toast: $toast) })
          } label: {
            Label("더 보기", systemImage: "ellipsis")
          }
          .disabled(blocks.busyHandle != nil)
        }
      }
    }
    .blockConfirmation($blocking, reporting: $reporting, toast: $toast)
    .dearbyToast($toast)
    .refreshable { await model.load(using: session) }
    .task {
      model.onChange = { store.apply($0) }
      #if DEBUG
        // 차단하기 확인(`DEARBY_FIXTURE_BLOCK=confirm`), 신고 뒤 차단 묻기(`afterReport`), 신고 시트(`report`)를 바로 띄운다
        if let card = model.card {
          let target = BlockTarget(handle: card.profile.handle, name: card.profile.name)
          switch DebugFixtures.value("BLOCK") {
          case "confirm": blocking = target
          case "afterReport":
            var next = target
            next.followsReport = true
            blocking = next
          case "report": reporting = target
          default: break
          }
        }
      #endif
      if announcesReceipt, !didAnnounce, let name = model.card?.profile.name {
        didAnnounce = true
        toast = ToastMessage("\(name)님의 명함을 받았어요")
      }
      await model.load(using: session)
      await model.loadCardToGive(using: session)
    }
    .confirmationDialog(
      "건넨 명함을 거둘까요?", isPresented: $isConfirmingWithdraw, titleVisibility: .visible
    ) {
      Button("거두기", role: .destructive) { model.withdrawGiven(using: session) }
    } message: {
      Text("거두면 \(model.card?.profile.name ?? "상대")님에게는 공개 프로필만 보여요. 이미 본 내용은 되돌릴 수 없어요")
    }
    .onChange(of: model.notice) { _, notice in
      guard let notice else { return }
      model.notice = nil
      toast = ToastMessage(notice)
    }
    .sheet(item: $sheet) { sheetContent($0) }
    .confirmationDialog(
      "받은 명함을 뺄까요?", isPresented: $isConfirmingRemove, titleVisibility: .visible
    ) {
      Button("빼기", role: .destructive) {
        Task {
          if await model.remove(using: session) {
            store.remove(id: model.id)
            dismiss()
          }
        }
      }
    } message: {
      Text("메모도 함께 사라지고 되살릴 수 없어요. 내가 건넨 명함은 그대로 남아요")
    }
    .alert("저장하지 못했어요", isPresented: failureBinding, presenting: model.failure) { _ in
      Button("확인", role: .cancel) {}
    } message: {
      Text($0)
    }
    .onChange(of: model.status) { _, status in
      // 뺐거나 건넨 사람이 탈퇴했다: 목록에서도 지운다
      if status == .notFound { store.remove(id: model.id) }
    }
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
  }

  @ViewBuilder
  private var stateOverlay: some View {
    switch model.status {
    case .notFound:
      ContentUnavailableView("찾을 수 없는 명함이에요", systemImage: "questionmark.folder")
        .background(Color(.screenBackground))
    case .failed:
      ContentUnavailableView {
        Label("명함을 불러오지 못했어요", systemImage: "person.crop.rectangle")
      } actions: {
        Button("다시 불러오기") { Task { await model.load(using: session) } }
          .buttonStyle(.dearby())
      }
      .background(Color(.screenBackground))
    default:
      EmptyView()
    }
  }

  @ViewBuilder
  private func sheetContent(_ sheet: DetailSheet) -> some View {
    switch sheet {
    case .memo:
      ReceivedCardMemoSheet(original: model.card?.memo) {
        await model.saveMemo($0, using: session)
      }
    case .activity:
      MetActivityPickerSheet(selectedID: model.card?.activity?.id, noneTitle: "활동 붙이지 않기") {
        model.setActivity($0, using: session)
      }
    case .card:
      CardPickerSheet(
        selectedID: model.card?.givenCard?.cardId ?? model.cardToGive?.id,
        onPick: { model.choose($0, using: session) }, title: "줄 명함")
    }
  }

  private var failureBinding: Binding<Bool> {
    Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })
  }
}

/// 받은 명함 상세의 묶음들(`List` 안에 놓는다). 값만 받아 그려서 미리보기에서 가짜 데이터로 본다
struct ReceivedCardSections: View {
  let card: ReceivedCard
  @Binding var toast: ToastMessage?
  /// "나도 명함 주기"로 나갈 내 명함의 이름. 아직 모르면 nil
  var cardToGive: String?
  /// 내 명함이 한 장도 없다(만들기로 안내한다)
  var hasNoCards = false
  /// 내 명함이 여러 장이다(`바꾸기`를 보인다)
  var canChangeCard = true
  var isGiving = false
  var onGive: () -> Void = {}
  var onPickCard: () -> Void = {}
  var onWithdraw: () -> Void = {}
  let onEditMemo: () -> Void
  let onPickActivity: () -> Void
  let onRemove: () -> Void

  @Environment(\.openURL) private var openURL

  private var profile: ReceivedProfile { card.profile }

  var body: some View {
    ProfileHeaderSection(profile: profile)
    giveSection

    Section {
      LabeledContent("만난 날") {
        Text(ReceivedCardLabels.metDay(card.metAt))
      }
      Button(action: onPickActivity) {
        HStack(spacing: 12) {
          Text("활동").foregroundStyle(Color(.textPrimary))
          Spacer(minLength: 8)
          Text(card.activity?.title ?? "붙이기")
            .foregroundStyle(card.activity == nil ? Color.accentColor : Color(.textSecondary))
            .lineLimit(2)
            .multilineTextAlignment(.trailing)
          DearbyChevron()
        }
        .contentShape(.rect)
      }
      .accessibilityLabel("만난 활동 \(card.activity?.title ?? "없음")")
      .accessibilityHint("내가 참가한 활동 가운데 하나를 붙이거나 바꿔요")
    } header: {
      DearbyListCaption("만난 곳")
    }

    Section {
      Button(action: onEditMemo) {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
          Text(card.memo ?? "메모 남기기")
            .foregroundStyle(card.memo == nil ? Color.accentColor : Color(.textPrimary))
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
          DearbyChevron()
        }
        .contentShape(.rect)
      }
      .accessibilityHint("메모를 고쳐요")
    } header: {
      // 일반 목록에서는 묶음 바닥글이 줄처럼 그려져서 안내를 제목에 붙인다
      DearbyListCaption("메모 · 본인만 봐요")
    }

    identitySection
    contactSection
    activitySection("참여 중인 활동", profile.participatingActivities)
    activitySection("지난 활동", profile.pastActivities)

    if !profile.projects.isEmpty {
      Section {
        ForEach(profile.projects) { project in
          NavigationLink {
            ProjectDetailView(project: project)
          } label: {
            ProjectRow(project: project)
          }
        }
      } header: {
        DearbyListCaption("프로젝트")
      }
    }

    Section {
      Button(role: .destructive, action: onRemove) {
        Text("받은 명함에서 빼기").frame(maxWidth: .infinity)
      }
    }
    .listRowSeparator(.hidden)
  }

  /// 나도 명함 주기(계약 02 "QR 교환"): QR을 찍어 받기만 한 상대에게 내 명함을 건넨다. 받은 직후가 아니어도 늘 있다.
  /// 건네기 전에는 채움 버튼과 나갈 명함의 이름 · `바꾸기`, 건넨 뒤에는 `○○ 명함을 줬어요`와 `바꾸기` · `거두기`다(`GiveCardPanel`)
  private var giveSection: some View {
    Section {
      GiveCardPanel(
        phase: card.givenCard.map { .given(cardName: $0.cardName) }
          ?? (hasNoCards ? .noCards : .ready(cardName: cardToGive)),
        recipientName: profile.name, canChangeCard: canChangeCard, isWorking: isGiving,
        onGive: onGive, onPickCard: onPickCard, onWithdraw: onWithdraw
      ) {
        NavigationLink(value: CardsRoute.newCard) {
          Text("명함 만들기")
        }
      }
      .listRowSeparator(.hidden)
    } header: {
      if card.givenCard == nil { DearbyListCaption("줄 명함") }
    }
  }

  /// 실명과 소속(현직업 전부 · 지금 상태 · 희망 직무). 받은 것이 없으면 묶음도 없다
  @ViewBuilder
  private var identitySection: some View {
    let status = profile.knownEmploymentStatus?.label
    let desired = profile.desiredJobs.map(\.name).joined(separator: ", ")
    if profile.realName != nil || !profile.currentJobs.isEmpty || status != nil || !desired.isEmpty
    {
      Section {
        if let realName = profile.realName {
          LabeledContent("실명") { Text(realName).textSelection(.enabled) }
        }
        ForEach(profile.currentJobs) { job in
          VStack(alignment: .leading, spacing: 1) {
            let chain = Text(
              ProfileJobText.chainPrefix(ancestors: job.organization.ancestors.map(\.name)) ?? ""
            )
            .font(.dearby(.body)).foregroundStyle(Color(.textSecondary))
            let name = Text(job.organization.name)
              .font(.dearby(.innerTitle)).foregroundStyle(Color(.textPrimary))
            Text("\(chain)\(name)")
              .lineLimit(1)
              .truncationMode(.middle)
            if let detail = ProfileJobText.detail(of: job) {
              Text(detail)
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
            }
          }
          .accessibilityElement(children: .combine)
        }
        if let status {
          LabeledContent("지금 상태") {
            Text(profile.seekingText.map { "\(status) · \($0)" } ?? status)
          }
        }
        if !desired.isEmpty {
          LabeledContent("희망 직무") { Text(desired).multilineTextAlignment(.trailing) }
        }
      } header: {
        DearbyListCaption("이름과 소속")
      }
    }
  }

  /// 이메일 · 전화: 누르면 메일 쓰기 · 전화 걸기, 길게 누르면 복사
  @ViewBuilder
  private var contactSection: some View {
    let rows = ProfileLinks.contactRows(profile.contacts)
    if !rows.isEmpty {
      Section {
        ForEach(rows) { row in
          Button {
            if let url = row.url { openURL(url) }
          } label: {
            HStack(spacing: 12) {
              Label {
                Text(row.value).dearbyText(.body).lineLimit(1)
              } icon: {
                Image(systemName: row.kind == .email ? "envelope" : "phone")
                  .foregroundStyle(Color.accentColor)
              }
              .foregroundStyle(Color(.textPrimary))
              .frame(maxWidth: .infinity, alignment: .leading)
              Image(systemName: "arrow.up.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(.textSecondary))
                .accessibilityHidden(true)
            }
            .contentShape(.rect)
          }
          .contextMenu {
            Button("복사", systemImage: "doc.on.doc") {
              UIPasteboard.general.string = row.value
              toast = ToastMessage("복사했어요")
            }
          }
          .accessibilityLabel("\(row.label) \(row.value)")
          .accessibilityHint(row.kind == .email ? "메일을 써요. 길게 누르면 복사해요" : "전화를 걸어요. 길게 누르면 복사해요")
        }
      } header: {
        DearbyListCaption("이메일 · 전화")
      }
    }
  }

  @ViewBuilder
  private func activitySection(_ title: String, _ all: [ReceivedActivityRecord]) -> some View {
    let records = all.filter { $0.activity != nil || $0.personal != nil }
    if !records.isEmpty {
      Section {
        ForEach(records) { record in
          HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
              if let personal = record.personal {
                // 목록에 없는 지난 활동의 개인 기록(활동이 없다): 이름 → 조직 · 종류 · 기간
                Text(personal.name)
                  .dearbyText(.innerTitle)
                  .foregroundStyle(Color(.textPrimary))
                  .lineLimit(2)
                if let caption = PersonalRecordLabels.caption(personal) {
                  Text(caption)
                    .dearbyText(.caption)
                    .foregroundStyle(Color(.textSecondary))
                    .lineLimit(2)
                }
              } else if let activity = record.activity {
                Text(activity.programName ?? activity.name)
                  .dearbyText(.innerTitle)
                  .foregroundStyle(Color(.textPrimary))
                  .lineLimit(2)
                if activity.programName != nil, !activity.name.isEmpty {
                  Text(activity.name)
                    .dearbyText(.caption)
                    .foregroundStyle(Color(.textSecondary))
                    .lineLimit(1)
                }
              }
              // 수료(본인 기록이면 `본인이 기록함`, 주최 측이면 날짜만)
              if let completion = MyActivityLabels.completionValue(record.completion) {
                Text("수료 \(completion)")
                  .dearbyText(.caption)
                  .foregroundStyle(Color(.textSecondary))
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if record.selfRecorded { DearbyBadge("본인이 기록함", kind: .muted) }
          }
          .accessibilityElement(children: .combine)
        }
      } header: {
        DearbyListCaption(title)
      }
    }
  }
}

#Preview("받은 항목이 많음") {
  @Previewable @State var toast: ToastMessage?
  NavigationStack {
    List {
      ReceivedCardSections(
        card: ReceivedCard.samples[0], toast: $toast, onEditMemo: {}, onPickActivity: {},
        onRemove: {}
      )
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("받은 명함")
  }
}

#Preview("거둔 뒤 · 다크") {
  @Previewable @State var toast: ToastMessage?
  NavigationStack {
    List {
      ReceivedCardSections(
        card: ReceivedCard.samples[1], toast: $toast, onEditMemo: {}, onPickActivity: {},
        onRemove: {}
      )
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("받은 명함")
  }
  .preferredColorScheme(.dark)
}
