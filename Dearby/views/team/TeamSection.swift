import SwiftUI

/// 활동 상세의 `팀` 묶음(서버 team.md, 계약 02 "## 팀"): 팀을 받거나 활동 안에서 팀을 꾸리는 활동, 또는 이미 팀에 들었을 때만 보인다.
/// * 머리 아래 한 줄: `팀으로 지원할 수 있어요 · 2~4명` · `팀으로만 지원해요 · 2~4명` · `활동 안에서 팀을 꾸려요 · 11월 30일 (월)까지`
/// * 받은 초대 · 내 팀에 온 합류 요청: `○○님이 알파 팀에 초대했어요`와 메시지, `답하기`(수락 · 거절과 답 메시지).
///   메시지가 있으면 ⋯의 `메시지 신고하기`(신고 시트를 같이 쓰고, 보낸 뒤 아직 차단하지 않은 사람이면 차단도 묻는다)
/// * 내 팀이 있으면 그 팀 줄(누르면 팀 화면), 없으면 `팀 만들기`(지원 전에는 아직 지원하지 않았을 때, 활동 안에서는 확정된 참가자,
///   수집한 활동은 모집 마감 전이면 누구나),
///   활동 안 팀 꾸리기 기간의 확정된 참가자에게는 `팀 찾기`와 `초대 받지 않기` 스위치
struct TeamSection: View {
  let activity: Activity
  let store: TeamStore
  let join: JoinModel
  let saving: ActivitySaveModel
  /// 이 활동의 확정된 참가자다
  let isParticipant: Bool
  @Binding var toast: ToastMessage?

  @Environment(SessionStore.self) private var session
  @Environment(\.openLogin) private var openLogin
  @State private var answering: TeamInvitation?
  @State private var isCreating = false
  @State private var reporting: BlockTarget?
  @State private var blocking: BlockTarget?

  private var settings: TeamSettings? { store.settings }
  /// 수집한 활동(바깥 신청): 팀 설정 없이 지원 전 팀을 꾸리고, 지원 · 결과는 팀장이 팀의 기록으로 남긴다
  private var selfRecorded: Bool { activity.joinMode == .external }
  private var formationOpen: Bool { settings?.formationOpen ?? false }

  /// 팀을 만들 수 있다: 지원 전 팀(팀을 받고 아직 지원하지 않음) 또는 활동 안 팀 꾸리기 기간의 확정된 참가자
  private var canCreate: Bool {
    guard store.myTeam == nil else { return false }
    // 모집 마감 뒤에는 서버가 지원 전 팀을 만들지 않는다(409 `TEAM_LOCKED`)
    if selfRecorded { return activity.recruitmentStatus != .closed }
    if formationOpen { return isParticipant }
    return (settings?.applyMode.acceptsTeams ?? false) && saving.record?.approvalStatus == nil
      && activity.recruitmentStatus != .closed
  }

  var body: some View {
    if store.isVisible || canCreate {
      Section {
        if let line = modeLine {
          Text(line)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .listRowSeparator(.hidden)
        }
        ForEach(store.received) { invitation in
          invitationRow(invitation)
        }
        if let team = store.myTeam {
          NavigationLink {
            TeamView(activity: activity, store: store, join: join, saving: saving)
          } label: {
            teamRow(team)
          }
        } else {
          if canCreate {
            Button {
              if session.userID == nil {
                openLogin { Task { await store.loadMine(using: session) } }
              } else {
                isCreating = true
              }
            } label: {
              Label("팀 만들기", systemImage: "person.3")
                .dearbyText(.innerTitle)
                .foregroundStyle(Color.accentColor)
                .frame(minHeight: 44, alignment: .leading)
            }
          }
          if formationOpen, isParticipant {
            NavigationLink {
              TeamFindView(store: store)
            } label: {
              Label("팀 찾기", systemImage: "magnifyingglass")
                .dearbyText(.innerTitle)
                .foregroundStyle(Color(.textPrimary))
                .frame(minHeight: 44, alignment: .leading)
            }
          }
        }
        if formationOpen, isParticipant, let optedOut = store.optedOut {
          Toggle(isOn: optOutBinding(optedOut)) {
            VStack(alignment: .leading, spacing: 2) {
              Text("초대 받지 않기").dearbyText(.innerTitle).foregroundStyle(Color(.textPrimary))
              Text("켜면 팀 찾기 목록에서 빠지고 초대를 받지 않아요. 합류 요청은 보낼 수 있어요")
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
            }
          }
          .tint(Color(.tealFill))
          .disabled(store.isWorking)
        }
      } header: {
        // 시트 · 알림창은 머리에 단다. 묶음(Section)에 달면 줄마다 붙어 서로 막아 열리지 않는다
        presentations(
          Text("팀")
            .dearbyText(.headline)
            .foregroundStyle(Color(.textPrimary))
            .textCase(nil))
      }
      .listRowInsets(.dearbyRow)
    }
  }

  /// 답하기 · 팀 만들기 시트, 메시지 신고 시트와 신고 뒤 차단 묻기
  private func presentations(_ content: some View) -> some View {
    content
      .sheet(item: $answering) { invitation in
        TeamAnswerSheet(invitation: invitation) { accept, reply in
          let failure = await store.answer(
            invitation, accept: accept, reply: reply, using: session)
          if failure == nil {
            toast = ToastMessage(
              accept
                ? (invitation.isJoinRequest
                  ? "\(invitation.sender.displayName)님이 팀원이 됐어요"
                  : "\(invitation.team.name) 팀에 들어갔어요")
                : "거절했어요")
          }
          return failure
        }
      }
      .blockConfirmation($blocking, reporting: $reporting, toast: $toast)
      #if DEBUG
        // 메시지 신고 시트(`DEARBY_FIXTURE_TEAMREPORT=sheet`)와 신고 뒤 차단 묻기(`afterReport`)를 바로 띄운다
        .task(id: store.received.first?.id) {
          guard let invitation = store.received.first else { return }
          try? await Task.sleep(for: .milliseconds(500))
          switch DebugFixtures.value("TEAMREPORT") {
          case "sheet": reporting = reportTarget(invitation)
          case "answer": answering = invitation
          case "afterReport":
            var next = reportTarget(invitation)
            next.message = nil
            next.followsReport = true
            blocking = next
          default: break
          }
        }
      #endif
      .sheet(isPresented: $isCreating) {
        TeamEditSheet(title: "팀 만들기", saveTitle: "만들기") { name, intro in
          let failure = await store.create(name: name, intro: intro, using: session)
          if failure == nil { toast = ToastMessage("\(name) 팀을 만들었어요") }
          return failure
        }
      }
  }

  private var modeLine: String? {
    if selfRecorded { return "지원은 바깥 사이트에서 하고, 지원함 · 합격 · 불합격은 팀장이 팀의 기록으로 남겨요" }
    guard let settings else { return nil }
    let size = settings.sizeText.map { " · \($0)" } ?? ""
    if settings.formationOpen, let to = settings.formationPeriod?.to {
      return "활동 안에서 팀을 꾸려요 · \(to.day.text(.parenthesized, today: .today()))까지"
    }
    switch settings.applyMode {
    case .team: return "팀으로만 지원해요\(size)"
    case .either: return "팀으로 지원할 수 있어요\(size)"
    case .individual: return settings.inActivity ? "활동이 시작하면 팀을 꾸려요\(size)" : nil
    }
  }

  private func teamRow(_ team: Team) -> some View {
    HStack(spacing: 12) {
      Image(systemName: "person.3.fill")
        .foregroundStyle(Color(.mintForeground))
        .frame(width: 44, height: 44)
        .background(Color(.tealSoft), in: .circle)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text("\(team.name) 팀")
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        Text(
          ["팀원 \(team.members.count)명", team.selfRecorded ? "" : team.status.label].filter {
            !$0.isEmpty
          }
          .joined(separator: " · ")
        )
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if store.isLeader(session) { DearbyBadge("팀장", kind: .mint) }
    }
    .accessibilityElement(children: .combine)
  }

  private func invitationRow(_ invitation: TeamInvitation) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(
        invitation.isJoinRequest
          ? "\(invitation.sender.displayName)님이 \(invitation.team.name) 팀에 합류를 요청했어요"
          : "\(invitation.sender.displayName)님이 \(invitation.team.name) 팀에 초대했어요"
      )
      .dearbyText(.innerTitle)
      .foregroundStyle(Color(.textPrimary))
      if let message = invitation.message {
        Text(message)
          .dearbyText(.body)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(3)
      }
      HStack(spacing: 4) {
        Button("답하기") { answering = invitation }
          .buttonStyle(.dearby(.mint, size: .small))
          .disabled(store.isWorking)
        Spacer(minLength: 0)
        // 신고는 메시지가 있을 때만(서버 report.md "팀 초대": 메시지가 없으면 보낸 사람을 프로필에서 신고한다)
        if invitation.message != nil {
          Menu {
            Button("메시지 신고하기", systemImage: "exclamationmark.bubble") {
              reporting = reportTarget(invitation)
            }
          } label: {
            Image(systemName: "ellipsis")
              .foregroundStyle(Color(.textSecondary))
              .frame(width: 44, height: 44)
              .contentShape(.rect)
          }
          .buttonStyle(.borderless)
          .accessibilityLabel("\(invitation.sender.displayName)님의 메시지 더 보기")
        }
      }
    }
    .padding(.vertical, 4)
  }

  /// 받은 초대 · 합류 요청의 메시지 신고 대상(보낸 사람)
  private func reportTarget(_ invitation: TeamInvitation) -> BlockTarget {
    BlockTarget(
      handle: invitation.sender.handle ?? "", name: invitation.sender.displayName,
      message: ReportedMessage(
        invitationID: invitation.id, isJoinRequest: invitation.isJoinRequest))
  }

  private func optOutBinding(_ current: Bool) -> Binding<Bool> {
    Binding(
      get: { store.optedOut ?? current },
      set: { on in
        Task {
          if let failure = await store.setOptedOut(on, using: session) {
            toast = ToastMessage(failure)
          }
        }
      })
  }
}
