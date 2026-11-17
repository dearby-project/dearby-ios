import SwiftUI

/// 팀 화면(서버 team.md "팀", 계약 02 "## 팀"): 이름 · 소개 · 상태 → 팀원(팀장 배지, 누르면 받은 명함이나 공개 프로필) →
/// 기다리는 초대(팀장은 `거두기`) → 팀장의 일(초대하기 · 팀 고치기 · 팀으로 지원 · 팀 지원 취소 · 해체) → 나가기.
/// * 팀원 줄의 ⋯(팀장, 고칠 수 있을 때): `팀장 넘기기` · `내보내기`
/// * 팀장이 나갈 때는 팀장을 넘길 사람을 고른다(혼자면 팀이 해체된다)
/// * 지원 전 팀은 서로 연락처를 나눈 사이라 팀원 줄 아래에 그 팀원의 연락처(공개한 것과 내게 건넨 명함에 담은 것, 서버 team.md "팀원의 연락처")를 두고,
///   받은 명함이 없으면 QR로 명함을 주고받기를 권한다. 활동 안 · 호스트가 나눈 팀은 연락처가 자동으로 공개되지 않는다고 알린다
struct TeamView: View {
  let activity: Activity
  let store: TeamStore
  let join: JoinModel
  let saving: ActivitySaveModel

  @Environment(SessionStore.self) private var session
  @Environment(ReceivedCardsStore.self) private var received
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openQRExchange) private var openQRExchange
  @Environment(\.dynamicTypeSize) private var typeSize
  @State private var toast: ToastMessage?
  @State private var isEditing = false
  @State private var isInviting = false
  @State private var isApplying = false
  @State private var asTeam = true
  @State private var confirm: Confirm?
  @State private var isChoosingSuccessor = false

  private enum Confirm: Identifiable {
    case remove(TeamMember)
    case leave
    case disband
    case cancelApplication

    var id: String {
      switch self {
      case .remove(let member): "remove-\(member.userId)"
      case .leave: "leave"
      case .disband: "disband"
      case .cancelApplication: "cancel"
      }
    }
  }

  private var team: Team? { store.myTeam }
  private var isLeader: Bool { store.isLeader(session) }

  var body: some View {
    List {
      Group {
        if let team {
          headSection(team)
          membersSection(team)
          if isLeader, !team.invitations.isEmpty { invitationsSection(team) }
          actionsSection(team)
        }
      }
      .listRowInsets(.dearbyRow)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("팀")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .disabled(store.isWorking)
    .refreshable { await store.loadMine(using: session) }
    .onChange(of: store.myTeam == nil) { _, gone in if gone { dismiss() } }
    .sheet(isPresented: $isEditing) {
      TeamEditSheet(
        title: "팀 고치기", saveTitle: "저장", initialName: team?.name ?? "",
        initialIntro: team?.intro ?? ""
      ) { name, intro in
        let failure = await store.update(name: name, intro: intro, using: session)
        if failure == nil { toast = ToastMessage("팀을 고쳤어요") }
        return failure
      }
    }
    .sheet(isPresented: $isInviting) { inviteSheet }
    .sheet(isPresented: $isApplying) {
      ApplySheet(
        activity: activity, purpose: .apply, model: join, chosen: saving.chosen, answers: []
      ) { trackIDs, answers in
        join.resetErrors()
        if let failure = await store.apply(trackIDs: trackIDs, answers: answers, using: session) {
          join.failure = failure
          return false
        }
        await saving.load(using: session)
        toast = ToastMessage("팀으로 지원했어요")
        return true
      } extraSections: {
        if let team {
          TeamApplyChoice(team: team, allowsIndividual: false, asTeam: $asTeam)
        }
      }
    }
    .alert(confirmTitle, isPresented: confirmBinding, presenting: confirm) { item in
      Button("돌아가기", role: .cancel) {}
      Button(confirmAction(item), role: .destructive) { run(item) }
    } message: { item in
      Text(confirmMessage(item))
    }
    .confirmationDialog(
      "팀장을 넘길 팀원을 골라 주세요", isPresented: $isChoosingSuccessor, titleVisibility: .visible
    ) {
      ForEach(team?.members.filter { !$0.leader } ?? []) { member in
        Button("\(member.displayName)에게 넘기고 나가기") {
          act(success: "팀에서 나왔어요") {
            await store.remove(
              session.userID ?? "", successor: member.userId, using: session)
          }
        }
      }
    }
  }

  // MARK: 묶음

  private func headSection(_ team: Team) -> some View {
    Section {
      VStack(alignment: .leading, spacing: 8) {
        Text("\(team.name) 팀")
          .dearbyText(.section)
          .foregroundStyle(Color(.textPrimary))
        if let intro = team.intro {
          Text(intro).dearbyText(.body).foregroundStyle(Color(.textPrimary))
        }
        HStack(spacing: 6) {
          if !team.status.label.isEmpty { DearbyBadge(team.status.label, kind: .mint) }
          if let origin = originLabel(team.origin) { DearbyBadge(origin, kind: .muted) }
        }
        Text(sizeLine(team))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .padding(.vertical, 6)
      .listRowSeparator(.hidden)
    }
  }

  private func membersSection(_ team: Team) -> some View {
    Section {
      ForEach(team.members) { member in
        memberRow(member, team: team)
        if member.sharesContacts {
          memberContacts(member)
        }
      }
    } header: {
      DearbyListCaption("팀원 \(team.members.count)명")
    } footer: {
      DearbyListCaption(
        team.origin == .preApply
          ? "지원 전에 꾸린 팀이라 팀원이 공개한 연락처와 내게 건넨 명함의 연락처가 보여요"
          : "이 팀의 팀원끼리는 연락처가 자동으로 공개되지 않아요. QR 교환이나 참가자 목록에서 연락처를 나눠 보세요")
    }
  }

  private func memberRow(_ member: TeamMember, team: Team) -> some View {
    HStack(spacing: 4) {
      NavigationLink {
        if let cardID = member.receivedCardId {
          ReceivedCardDetailView(
            id: cardID, initial: received.items.first { $0.id == cardID }, store: received)
        } else if let card = received.items.first(where: { $0.profile.handle == member.handle }) {
          ReceivedCardDetailView(id: card.id, initial: card, store: received)
        } else if let handle = member.handle {
          PublicProfileView(handle: handle)
        }
      } label: {
        HStack(spacing: 12) {
          DearbyAvatar(
            name: member.displayName, imageURL: URL.web(member.imageUrl), diameter: 40,
            style: .headline)
          VStack(alignment: .leading, spacing: 1) {
            Text(member.displayName)
              .dearbyText(.innerTitle)
              .foregroundStyle(Color(.textPrimary))
            if let handle = member.handle {
              Text("@\(handle)").dearbyText(.caption).foregroundStyle(Color(.textSecondary))
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          if member.leader { DearbyBadge("팀장", kind: .mint) }
        }
        .accessibilityElement(children: .combine)
      }
      .disabled(member.handle == nil)
      if isLeader, team.editable, member.userId != session.userID {
        Menu {
          Button("팀장 넘기기", systemImage: "crown") {
            act(success: "\(member.displayName)님이 팀장이 됐어요") {
              await store.makeLeader(member, using: session)
            }
          }
          Button("내보내기", systemImage: "person.badge.minus", role: .destructive) {
            confirm = .remove(member)
          }
        } label: {
          Image(systemName: "ellipsis")
            .foregroundStyle(Color(.textSecondary))
            .frame(width: 44, height: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("\(member.displayName)님 더 보기")
      }
    }
  }

  /// 팀원 줄 아래의 연락처: 이메일 · 전화 줄과 메신저 로고 줄. 받은 명함이 없으면 명함 주고받기를 권한다
  @ViewBuilder
  private func memberContacts(_ member: TeamMember) -> some View {
    // 큰 글씨에서는 사진 열만큼 들이지 않는다(값이 잘리지 않게)
    let indent: CGFloat = typeSize.isAccessibilitySize ? 0 : 52
    let contacts = member.contacts ?? []
    ForEach(ProfileLinks.contactRows(contacts)) { row in
      ProfileContactLine(row: row, toast: $toast)
        .padding(.leading, indent)
        .listRowSeparator(.hidden)
    }
    let messengers = ProfileLinks.groups(socialLinks: [], contacts: contacts, links: [])
    ForEach(messengers) { group in
      ProfileLinkGroupView(group: group)
        .padding(.leading, indent)
        .padding(.bottom, 4)
        .listRowSeparator(.hidden)
    }
    if member.receivedCardId == nil {
      VStack(alignment: .leading, spacing: 8) {
        Text(
          contacts.isEmpty
            ? "\(member.displayName)님에게 받은 명함이 없어요. 명함을 주고받으면 연락처가 여기 보여요"
            : "\(member.displayName)님에게 받은 명함이 없어요. 명함을 주고받으면 담긴 연락처도 보여요"
        )
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        Button("QR로 명함 주고받기", systemImage: "qrcode") { openQRExchange() }
          .buttonStyle(.dearby(.mint, size: .small))
      }
      .padding(.leading, indent)
      .padding(.bottom, 4)
      .listRowSeparator(.hidden)
    }
  }

  private func invitationsSection(_ team: Team) -> some View {
    Section {
      ForEach(team.invitations) { invitation in
        HStack(spacing: 12) {
          VStack(alignment: .leading, spacing: 2) {
            Text(
              invitation.isJoinRequest
                ? "\(invitation.sender.displayName)님의 합류 요청" : "\(invitation.user.displayName)님"
            )
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            Text(invitation.message ?? (invitation.isJoinRequest ? "답을 기다려요" : "수락을 기다려요"))
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .lineLimit(2)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          if !invitation.isJoinRequest {
            Button("거두기") {
              act(success: "초대를 거뒀어요") { await store.cancel(invitation, using: session) }
            }
            .buttonStyle(.dearby(.outline, size: .small))
          }
        }
      }
    } header: {
      DearbyListCaption("기다리는 초대")
    }
  }

  @ViewBuilder
  private func actionsSection(_ team: Team) -> some View {
    Section {
      VStack(spacing: 10) {
        if isLeader, team.editable {
          if !team.isFull {
            Button("팀원 초대하기") { isInviting = true }
              .buttonStyle(.dearby(size: .large, fillsWidth: true))
          }
          Button("이름 · 소개 고치기") { isEditing = true }
            .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        }
        if isLeader, team.origin == .preApply, team.status == .forming,
          activity.recruitmentStatus == .open
        {
          Button("팀으로 지원") { openApply() }
            .buttonStyle(.dearby(.mint, size: .large, fillsWidth: true))
            .disabled(!team.hasValidSize)
          if !team.hasValidSize {
            Text(sizeLine(team)).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
          }
        }
        if isLeader, team.status == .applied {
          Button("팀 지원 취소") { confirm = .cancelApplication }
            .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        }
        Button(isLeader && team.members.count == 1 ? "팀 해체" : "팀에서 나가기") {
          if isLeader, team.members.count > 1 {
            isChoosingSuccessor = true
          } else {
            confirm = isLeader ? .disband : .leave
          }
        }
        .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        .foregroundStyle(Color(.danger))
      }
      .padding(.vertical, 8)
      .listRowSeparator(.hidden)
    }
  }

  // MARK: 초대

  private var inviteSheet: some View {
    let inActivity = store.settings?.formationOpen == true && team?.origin != .preApply
    let memberHandles = Set(team?.members.compactMap(\.handle) ?? [])
    let people: [TeamInvitee] =
      inActivity
      ? store.candidates.filter { $0.teamId == nil }.map {
        TeamInvitee(
          id: $0.userId, handle: $0.handle, userID: $0.userId, name: $0.displayName,
          detail: $0.bio)
      }
      : received.items.filter { !memberHandles.contains($0.profile.handle) }.map {
        TeamInvitee(
          id: $0.id, handle: $0.profile.handle, userID: nil, name: $0.profile.name,
          detail: "@\($0.profile.handle)")
      }
    return TeamInviteSheet(
      people: people,
      note: inActivity
        ? "같은 활동의 확정된 참가자 가운데 팀이 없는 사람" : "서로 명함을 주고받은 사람이나 참가자 목록에서 서로 켠 사람만 초대할 수 있어요",
      allowsHandle: !inActivity
    ) { person, message in
      let failure = await store.invite(
        handle: person.handle, userID: person.userID, message: message, using: session)
      if failure == nil { toast = ToastMessage("\(person.name)님을 초대했어요") }
      return failure
    }
    .task {
      if inActivity {
        await store.loadFormation(using: session)
      } else {
        await received.load(using: session)
      }
    }
  }

  // MARK: 동작

  private func openApply() {
    Task {
      guard await join.loadQuestions(using: session) else {
        toast = ToastMessage("지원서를 불러오지 못했어요. 다시 시도해 주세요")
        return
      }
      join.resetErrors()
      asTeam = true
      isApplying = true
    }
  }

  private func act(success: String, _ work: @escaping () async -> String?) {
    Task {
      if let failure = await work() {
        toast = ToastMessage(failure)
      } else {
        toast = ToastMessage(success)
      }
    }
  }

  private func run(_ item: Confirm) {
    switch item {
    case .remove(let member):
      act(success: "\(member.displayName)님을 내보냈어요") {
        await store.remove(member.userId, using: session)
      }
    case .leave:
      act(success: "팀에서 나왔어요") {
        await store.remove(session.userID ?? "", using: session)
      }
    case .disband:
      act(success: "팀을 해체했어요") { await store.disband(using: session) }
    case .cancelApplication:
      act(success: "팀 지원을 취소했어요") {
        let failure = await store.cancelApplication(using: session)
        if failure == nil { await saving.load(using: session) }
        return failure
      }
    }
  }

  private var confirmBinding: Binding<Bool> {
    Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } })
  }

  private var confirmTitle: String {
    switch confirm {
    case .remove(let member): "\(member.displayName)님을 내보낼까요"
    case .leave: "팀에서 나갈까요"
    case .disband: "팀을 해체할까요"
    case .cancelApplication: "팀 지원을 취소할까요"
    case nil: ""
    }
  }

  private func confirmAction(_ item: Confirm) -> String {
    switch item {
    case .remove: "내보내기"
    case .leave: "나가기"
    case .disband: "해체하기"
    case .cancelApplication: "지원 취소"
    }
  }

  private func confirmMessage(_ item: Confirm) -> String {
    let applied = team?.status == .applied
    return switch item {
    case .remove:
      applied ? "그 사람의 신청도 함께 취소돼요" : "다시 초대할 수 있어요"
    case .leave:
      applied ? "내 신청만 취소되고 팀은 그대로예요" : "다시 초대받으면 들어올 수 있어요"
    case .disband: "팀이 사라져요. 되돌릴 수 없어요"
    case .cancelApplication: "팀원 모두의 신청이 취소되고 팀은 꾸리는 중으로 돌아가요"
    }
  }

  // MARK: 글

  private func originLabel(_ origin: TeamOrigin) -> String? {
    switch origin {
    case .inActivity: "활동 안에서 꾸린 팀"
    case .host: "호스트가 나눈 팀"
    case .preApply, .unknown: nil
    }
  }

  private func sizeLine(_ team: Team) -> String {
    let range =
      switch (team.minMembers, team.maxMembers) {
      case (let min?, let max?): " · \(min)~\(max)명까지 지원할 수 있어요"
      case (let min?, nil): " · \(min)명부터 지원할 수 있어요"
      case (nil, let max?): " · \(max)명까지"
      default: ""
      }
    return "팀원 \(team.members.count)명\(range)"
  }
}

/// 팀 찾기(활동 안 팀 꾸리기 기간, 서버 team.md "팀 찾기 목록"): 팀이 없는 참가자(이름 · 한 줄 소개)와 팀 목록(합류 요청).
/// 연락처는 보이지 않는다. 내가 팀장이면 사람 줄에 `초대`, 팀이 없으면 팀 줄에 `합류 요청`
struct TeamFindView: View {
  let store: TeamStore
  @Environment(SessionStore.self) private var session
  @State private var toast: ToastMessage?
  @State private var requesting: Team?
  @State private var inviting: TeamCandidate?

  var body: some View {
    List {
      Group {
        Section {
          let people = store.candidates.filter { $0.teamId == nil }
          if people.isEmpty {
            Text("팀이 없는 참가자가 없어요").dearbyText(.body).foregroundStyle(Color(.textSecondary))
          }
          ForEach(people) { person in
            HStack(spacing: 12) {
              DearbyAvatar(
                name: person.displayName, imageURL: URL.web(person.imageUrl), diameter: 40,
                style: .headline)
              VStack(alignment: .leading, spacing: 1) {
                Text(person.displayName).dearbyText(.innerTitle).foregroundStyle(
                  Color(.textPrimary))
                if let bio = person.bio {
                  Text(bio).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
                    .lineLimit(2)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              if store.isLeader(session), store.myTeam?.isFull == false {
                Button("초대") { inviting = person }
                  .buttonStyle(.dearby(.mint, size: .small))
              }
            }
          }
        } header: {
          DearbyListCaption("팀이 없는 참가자")
        }
        Section {
          if store.teams.isEmpty {
            Text("아직 팀이 없어요").dearbyText(.body).foregroundStyle(Color(.textSecondary))
          }
          ForEach(store.teams) { team in
            HStack(spacing: 12) {
              VStack(alignment: .leading, spacing: 2) {
                Text("\(team.name) 팀").dearbyText(.innerTitle).foregroundStyle(Color(.textPrimary))
                Text(
                  "팀원 \(team.members.count)명" + (team.intro.map { " · \($0)" } ?? "")
                )
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
                .lineLimit(2)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              if store.myTeam == nil, !team.isFull, team.leaderId != nil {
                Button("합류 요청") { requesting = team }
                  .buttonStyle(.dearby(.mint, size: .small))
              }
            }
          }
        } header: {
          DearbyListCaption("팀")
        }
      }
      .listRowInsets(.dearbyRow)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("팀 찾기")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .refreshable { await store.loadFormation(using: session) }
    .task { await store.loadFormation(using: session) }
    .sheet(item: $requesting) { team in
      TeamJoinRequestSheet(team: team) { message in
        let failure = await store.requestJoin(team, message: message, using: session)
        if failure == nil { toast = ToastMessage("\(team.name) 팀에 합류를 요청했어요") }
        return failure
      }
    }
    .sheet(item: $inviting) { person in
      TeamInviteSheet(
        people: [
          TeamInvitee(
            id: person.userId, handle: person.handle, userID: person.userId,
            name: person.displayName, detail: person.bio)
        ], note: "초대할 사람", allowsHandle: false
      ) { invitee, message in
        let failure = await store.invite(
          handle: invitee.handle, userID: invitee.userID, message: message, using: session)
        if failure == nil { toast = ToastMessage("\(invitee.name)님을 초대했어요") }
        return failure
      }
    }
  }
}
