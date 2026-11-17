import SwiftUI

/// 앱 참여 활동(`INSTANT` · `APPROVAL`)의 아래 막대(웹 JoinBar, docs/flows/hosting.md의 표와 같은 글).
/// 바깥 신청 링크 버튼 자리에 놓인다. 내 기록의 승인 상태로 정한다:
///
/// | 내 기록 | 모집 | 막대 |
/// | --- | --- | --- |
/// | 없음 · 로그아웃 | 모집 중 | `참여하기`(바로 참여) · `참여 신청`(개설자 승인) → 신청 시트 |
/// | 없음 | 모집 예정 · 마감 | 누를 수 없는 `모집 예정` · `모집 마감` |
/// | 대기 | 무관 | `승인 대기 중` · `지원서` · `신청 취소` |
/// | 승인 | 무관 | `참여 확정`(수료면 `수료했어요`) · `지원서` · `참여 취소` |
/// | 거절 | 모집 중이고 개설자 승인 | `참여하지 못했어요` · `지원서` · `다시 신청` |
///
/// 모집 중이고 지원할 때 고르는 구분이 있으면 대기 · 승인에서 `지원서` 시트의 `트랙 바꾸기`로 고른 트랙을 바꾼다(계약 02).
/// 팀(서버 team.md): 팀으로만 받는 활동은 팀이 없으면 `팀 만들기`, 팀장이면 `팀으로 지원`, 팀원이면 누를 수 없는 `팀장이 지원해요`.
/// 개인 또는 팀을 받는 활동에서 내가 팀장이면 신청 시트에 지원 방식 묶음(`TeamApplyChoice`)이 붙는다.
/// 팀으로 지원한 신청의 트랙 · 답은 팀장만 바꾼다(팀 지원을 다시 보낸다).
/// 이 활동을 관리하는 사람(`activity.edit`, `GET …/my-permissions`)에게는 막대 대신 웹에서 관리한다는 한 줄이다
struct JoinBar: View {
  let activity: Activity
  let model: JoinModel
  let saving: ActivitySaveModel
  let teams: TeamStore
  @Binding var toast: ToastMessage?
  /// 모집 상태가 그 사이 바뀌었다(409 `RECRUITMENT_NOT_OPEN`): 활동을 다시 받는다
  let reloadActivity: () -> Void

  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.openLogin) private var openLogin
  @Environment(\.openCreateProfile) private var openCreateProfile
  @State private var sheet: ApplySheetPurpose?
  @State private var isViewing = false
  @State private var isConfirmingCancel = false
  @State private var isPreparing = false
  @State private var isCreatingTeam = false
  /// 신청 시트에서 팀으로 지원한다
  @State private var asTeam = false

  private var approval: MyApprovalStatus? { saving.record?.approvalStatus }
  private var isOpen: Bool { activity.recruitmentStatus == .open }
  private var hasApplyGroups: Bool { activity.trackGroups.contains(where: \.isChosenOnApply) }
  private var applyMode: TeamApplyMode { teams.settings?.applyMode ?? .individual }
  /// 내가 팀장인, 지원할 수 있는 지원 전 팀
  private var leadingTeam: Team? {
    guard let team = teams.myTeam, teams.isLeader(session), team.origin == .preApply else {
      return nil
    }
    return team
  }
  /// 팀으로 지원한 신청이다(트랙 · 답은 팀장만 바꾼다)
  private var isTeamApplication: Bool { saving.record?.teamId != nil }
  private var canChangeOwnApplication: Bool { !isTeamApplication || leadingTeam != nil }

  var body: some View {
    content
      .sheet(item: $sheet) { purpose in
        ApplySheet(
          activity: activity, purpose: purpose, model: model, chosen: saving.chosen,
          answers: model.application?.answers ?? []
        ) { trackIDs, answers in
          await send(purpose, trackIDs: trackIDs, answers: answers)
        } extraSections: {
          if purpose == .apply, let team = leadingTeam {
            TeamApplyChoice(team: team, allowsIndividual: applyMode != .team, asTeam: $asTeam)
          }
        }
      }
      .sheet(isPresented: $isCreatingTeam) {
        TeamEditSheet(title: "팀 만들기", saveTitle: "만들기") { name, intro in
          let failure = await teams.create(name: name, intro: intro, using: session)
          if failure == nil { toast = ToastMessage("\(name) 팀을 만들었어요") }
          return failure
        }
      }
      .sheet(isPresented: $isViewing) {
        MyApplicationSheet(
          activity: activity, application: model.application, chosen: saving.chosen,
          canRevise: approval == .pending && isOpen && !(model.questions ?? []).isEmpty
            && canChangeOwnApplication,
          canChangeTracks: isOpen && hasApplyGroups
            && (approval == .pending || approval == .approved) && canChangeOwnApplication
        ) { purpose in
          isViewing = false
          Task {
            // 지원서 시트가 내려간 뒤에 연다(시트 둘이 겹쳐 뜨지 않게)
            try? await Task.sleep(for: .milliseconds(450))
            await open(purpose)
          }
        }
      }
      .alert(
        approval == .pending ? "신청 취소" : "참여 취소", isPresented: $isConfirmingCancel
      ) {
        Button("돌아가기", role: .cancel) {}
        Button("취소하기", role: .destructive) {
          let message = approval == .pending ? "신청을 취소했어요" : "참여를 취소했어요"
          Task {
            await saving.remove(using: session)
            if saving.record == nil { toast = ToastMessage(message) }
          }
        }
      } message: {
        Text("취소하면 이 활동의 내 기록이 지워져요. 낸 지원서도 함께 지워져요")
      }
      .task(id: approval) {
        if approval != nil { await model.loadApplication(using: session) }
      }
  }

  @ViewBuilder
  private var content: some View {
    if model.isHost {
      Text("내가 관리하는 활동이에요. 신청자 관리는 웹에서 해요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: 44)
        .padding(.horizontal, 16)
        .dearbyCardSurface(cornerRadius: DearbyRadius.card)
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 8)
    } else {
      bar
    }
  }

  @ViewBuilder
  private var bar: some View {
    switch approval {
    case nil, .unknown:
      if isOpen {
        if session.userID != nil, teams.myTeam != nil, leadingTeam == nil,
          applyMode.acceptsTeams, teams.myTeam?.origin == .preApply
        {
          // 지원 전 팀의 팀원은 개인으로 지원할 수 없다(서버 409 `IN_TEAM`). 팀장이 지원한다
          DearbyBottomCTAButton(title: "팀장이 지원해요", isEnabled: false) {}
        } else if applyMode == .team, leadingTeam == nil {
          DearbyBottomCTAButton(title: "팀 만들기", isEnabled: !teams.isWorking) {
            startTeam()
          }
        } else {
          DearbyBottomCTAButton(
            title: applyMode == .team
              ? "팀으로 지원" : (activity.joinMode == .instant ? "참여하기" : "참여 신청"),
            isEnabled: !isPreparing && !saving.isBusy
          ) { start() }
        }
      } else {
        DearbyBottomCTAButton(
          title: activity.recruitmentStatus == .upcoming ? "모집 예정" : "모집 마감", isEnabled: false
        ) {}
      }
    case .pending:
      statusBar("승인 대기 중") { cancelButton("신청 취소") }
    case .approved:
      statusBar(saving.record?.completion != nil ? "수료했어요" : "참여 확정") {
        cancelButton("참여 취소")
      }
    case .rejected:
      statusBar("참여하지 못했어요") {
        // 바로 참여는 거절을 우회하지 못한다(서버 409 `APPLICATION_REJECTED`)
        if isOpen, activity.joinMode == .approval {
          Button("다시 신청") { start() }
            .buttonStyle(.dearby(.primary, size: .small))
            .disabled(isPreparing)
        }
      }
    }
  }

  /// 신청한 뒤의 막대: 상태 글 · `지원서` · 오른쪽 동작
  private func statusBar(_ text: String, @ViewBuilder trailing: () -> some View) -> some View {
    let status = Text(text)
      .dearbyText(.innerTitle)
      .foregroundStyle(Color(.textPrimary))
      .accessibilityAddTraits(.updatesFrequently)
    let buttons = HStack(spacing: 8) {
      Button("지원서") { isViewing = true }
        .buttonStyle(.dearby(.outline, size: .small))
      trailing()
    }
    // 큰 글씨에서 한 줄에 들어가지 않으면 상태 글 아래로 단추를 내린다
    return ViewThatFits(in: .horizontal) {
      HStack(spacing: 8) {
        status.frame(maxWidth: .infinity, alignment: .leading)
        buttons.fixedSize()
      }
      .padding(.leading, 20)
      .padding(.trailing, 10)
      VStack(alignment: .leading, spacing: 8) {
        status
        buttons
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 12)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(minHeight: 64)
    .dearbyCardSurface(cornerRadius: DearbyRadius.card)
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.bottom, 8)
  }

  private func cancelButton(_ title: String) -> some View {
    Button(title) { isConfirmingCancel = true }
      .buttonStyle(.dearby(.outline, size: .small))
      .foregroundStyle(Color(.danger))
      .disabled(saving.isBusy)
  }

  // MARK: 흐름

  /// 참여하기 · 참여 신청 · 다시 신청: 로그인 → 프로필(개설자에게 이름이 가서) → 질문을 받은 뒤 시트
  private func start() {
    if session.userID == nil {
      openLogin { Task { await saving.load(using: session) } }
      return
    }
    if case .missing = profile.status {
      openCreateProfile()
      return
    }
    asTeam = leadingTeam != nil
    Task { await open(.apply) }
  }

  /// 팀으로만 받는 활동에서 팀이 없다: 로그인 → 프로필 → 팀 만들기
  private func startTeam() {
    if session.userID == nil {
      openLogin { Task { await teams.loadMine(using: session) } }
      return
    }
    if case .missing = profile.status {
      openCreateProfile()
      return
    }
    isCreatingTeam = true
  }

  private func open(_ purpose: ApplySheetPurpose) async {
    isPreparing = true
    defer { isPreparing = false }
    guard await model.loadQuestions(using: session) else {
      toast = ToastMessage("지원서를 불러오지 못했어요. 다시 시도해 주세요")
      return
    }
    model.resetErrors()
    sheet = purpose
  }

  private func send(_ purpose: ApplySheetPurpose, trackIDs: [String], answers: [AnswerBody]?)
    async -> Bool
  {
    let before = approval
    // 팀으로 지원(처음이거나, 팀으로 지원한 신청의 트랙 · 답을 팀장이 바꿈): 팀 지원을 보내고 내 기록을 다시 받는다
    if (purpose == .apply && asTeam && leadingTeam != nil)
      || (purpose != .apply && isTeamApplication && leadingTeam != nil)
    {
      model.resetErrors()
      if let failure = await teams.apply(trackIDs: trackIDs, answers: answers, using: session) {
        model.failure = failure
        return false
      }
      await saving.load(using: session)
      await model.loadApplication(using: session)
      toast = ToastMessage(purpose == .apply ? "팀으로 지원했어요" : "팀 지원을 고쳤어요")
      return true
    }
    guard let mine = await model.apply(trackIDs: trackIDs, answers: answers, using: session)
    else {
      if model.failure == "모집 중이 아니에요" { reloadActivity() }
      return false
    }
    saving.adopt(mine)
    let message =
      switch purpose {
      case .revise: "지원서를 고쳤어요"
      case .changeTracks: "트랙을 바꿨어요"
      case .apply:
        mine.approvalStatus == .approved && before != .approved ? "참여가 확정됐어요" : "참여를 신청했어요"
      }
    toast = ToastMessage(message)
    return true
  }
}

/// 내 지원서(`GET /v1/my-applications/{id}`): 고른 트랙과 질문 · 낸 답 줄. 대기 중이고 모집 중이면 `답 고치기`,
/// 모집 중이고 지원할 때 고르는 구분이 있으면 `트랙 바꾸기`
struct MyApplicationSheet: View {
  let activity: Activity
  let application: MyApplication?
  let chosen: Set<String>
  let canRevise: Bool
  let canChangeTracks: Bool
  let open: (ApplySheetPurpose) -> Void
  @Environment(\.dismiss) private var dismiss

  private var trackLines: [(group: String, track: String)] {
    let ids = Set(application?.trackIds ?? Array(chosen))
    return activity.trackGroups.filter(\.isChosenOnApply).compactMap { group in
      group.tracks.first { ids.contains($0.id) }.map { (group.name, $0.name) }
    }
  }

  var body: some View {
    NavigationStack {
      List {
        Group {
          if !trackLines.isEmpty {
            Section {
              ForEach(trackLines, id: \.group) { line in
                LabeledContent(line.group) { Text(line.track) }
              }
            } header: {
              DearbyListCaption("트랙")
            }
          }
          Section {
            if let answers = application?.answers, !answers.isEmpty {
              ForEach(answers, id: \.questionId) { answer in
                VStack(alignment: .leading, spacing: 2) {
                  Text(answer.title)
                    .dearbyText(.caption)
                    .foregroundStyle(Color(.textSecondary))
                  Text(ApplicationText.answerText(answer))
                    .dearbyText(.body)
                    .foregroundStyle(Color(.textPrimary))
                    .textSelection(.enabled)
                }
                .accessibilityElement(children: .combine)
              }
            } else {
              Text(application == nil ? "지원서를 불러오는 중이에요" : "낸 답이 없어요")
                .dearbyText(.body)
                .foregroundStyle(Color(.textSecondary))
            }
          } header: {
            DearbyListCaption("낸 답")
          }
          if canRevise || canChangeTracks {
            Section {
              VStack(spacing: 10) {
                if canChangeTracks {
                  Button("트랙 바꾸기") { open(.changeTracks) }
                    .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
                }
                if canRevise {
                  Button("답 고치기") { open(.revise) }
                    .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
                }
              }
              .padding(.top, 8)
              .listRowSeparator(.hidden)
            }
          }
        }
        .listRowInsets(.dearbyRow)
        .dearbyRowSurface()
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle("내 지원서")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button(role: .close) { dismiss() }
        }
        .sharedBackgroundVisibility(.hidden)
      }
    }
    .presentationDetents([.medium, .large])
  }
}

extension ApplySheetPurpose: Identifiable {
  var id: Self { self }
}
