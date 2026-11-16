import SwiftUI

/// 활동 상세의 `팀` 묶음(서버 team.md, 계약 02 "## 팀"): 팀을 받거나 활동 안에서 팀을 꾸리는 활동, 또는 이미 팀에 들었을 때만 보인다.
/// * 머리 아래 한 줄: `팀으로 지원할 수 있어요 · 2~4명` · `팀으로만 지원해요 · 2~4명` · `활동 안에서 팀을 꾸려요 · 11월 30일 (월)까지`
/// * 받은 초대 · 내 팀에 온 합류 요청: `○○님이 알파 팀에 초대했어요`와 메시지, `답하기`(수락 · 거절과 답 메시지)
/// * 내 팀이 있으면 그 팀 줄(누르면 팀 화면), 없으면 `팀 만들기`(지원 전에는 아직 지원하지 않았을 때, 활동 안에서는 확정된 참가자),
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

  private var settings: TeamSettings? { store.settings }
  private var formationOpen: Bool { settings?.formationOpen ?? false }

  /// 팀을 만들 수 있다: 지원 전 팀(팀을 받고 아직 지원하지 않음) 또는 활동 안 팀 꾸리기 기간의 확정된 참가자
  private var canCreate: Bool {
    guard store.myTeam == nil else { return false }
    if formationOpen { return isParticipant }
    return (settings?.applyMode.acceptsTeams ?? false) && saving.record?.approvalStatus == nil
      && activity.recruitmentStatus != .closed
  }

  var body: some View {
    if store.isVisible {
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
        Text("팀")
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
          .textCase(nil)
      }
      .listRowInsets(.dearbyRow)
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
      .sheet(isPresented: $isCreating) {
        TeamEditSheet(title: "팀 만들기", saveTitle: "만들기") { name, intro in
          let failure = await store.create(name: name, intro: intro, using: session)
          if failure == nil { toast = ToastMessage("\(name) 팀을 만들었어요") }
          return failure
        }
      }
    }
  }

  private var modeLine: String? {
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
          ["팀원 \(team.members.count)명", team.status.label].filter { !$0.isEmpty }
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
      Button("답하기") { answering = invitation }
        .buttonStyle(.dearby(.mint, size: .small))
        .disabled(store.isWorking)
    }
    .padding(.vertical, 4)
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
