import SwiftUI

/// 활동 상세(시안 ③ ④): `GET /v1/activities/{id}` 응답으로 서버가 주는 것만 그린다(머리 → 일정 → 자격 → 장소 → 주최 → 구분 → 참여비 · 혜택).
/// 목록에서 열었으면 이미 가진 요약으로 머리를 먼저 그리고 응답이 오면 나머지를 채운다. 없는 활동(404)은 빈 상태 하나만 둔다.
/// 구분이 있으면 머리의 구분 줄에서 묶음마다 항목을 고르고, 화면의 값은 고른 항목으로 해석한 것이다(시안 ③-c ~ ③-i).
/// 머리 아래 행동 줄에서 지원함 · 찜으로 담고 바꾸고 뺀다(`ActivitySaveModel`, 로그아웃 상태면 로그인 시트를 거쳐 이어 담는다).
/// 담긴 활동이면 고른 구분은 내 기록의 것이고, 담긴 뒤 구분을 바꾸면 기록도 바꾼다. 고른 뒤 값이 달라진 칸은 아래 토스트로 알린다(③-i).
/// 모집 중이면 아래에 떠 있는 버튼이 신청 링크(없으면 공식 안내)를, 아니면 공식 안내를 연다.
/// 앱에서 참여하는 활동(`INSTANT` · `APPROVAL`)은 그 자리가 참여 막대다(`JoinBar`: 신청 · 지원서 · 취소).
/// 이 화면은 `NavigationStack` 안에 push한다(탭 막대는 숨긴다). 겹침 확인은 일정 카드의 `내 캘린더와 겹치는지 보기`(`CalendarOverlapRow`). 지도는 이슈 #19의 다음 차례
struct ActivityDetailView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openURL) private var openURL
  @Environment(\.openLogin) private var openLogin
  @State private var store: ActivityDetailStore
  @State private var saving: ActivitySaveModel
  /// 앱 참여 신청(지원서 질문 · 낸 답)
  @State private var join: JoinModel
  /// 팀(설정 · 내 팀 · 초대)
  @State private var teams: TeamStore
  /// 선발 과정 · 일정 카드의 재료. 없는 서버이거나 받지 못하면 지금의 일정 묶음을 그린다
  @State private var timeline: ActivityTimelineStore
  @State private var isChoosingTrack = false
  @State private var showsCalendarFeed = false
  /// 시간표가 있으면 "시간표" 묶음에서 시간표 화면으로 간다
  @State private var timetable: ActivityTimetableStore
  /// 챕터와 과제
  @State private var curriculum: CurriculumStore
  @State private var openedAssignment: ActivityAssignment?
  /// 열자마자 띄울 과제(과제 알림). 과제를 받으면 한 번 띄우고 비운다
  @State private var pendingAssignmentID: String?
  @State private var program: PushedProgram?
  @State private var toast: ToastMessage?
  /// 선발 결과 묻기에서 `아직 몰라요`로 접은 질문
  @State private var answers = StageAnswerModel()
  /// 선발 결과를 남긴 지원함을 빼기 전에 묻는다
  @State private var confirmsRemoval = false
  /// 참여 막대가 없는 사람(개설자)이 담기 메뉴에서 신청 · 참여를 취소할 때의 확인
  @State private var confirmsApplicationCancel = false
  /// 모집 예정인 활동에 "열리면 알림"을 걸었는지
  @State private var isAlerted = false
  @State private var isChangingAlert = false
  /// 내 참가자 목록 상태. 호스트가 켰고 내가 확정된 참가자면 `참가자` 줄을 둔다
  @State private var contactShare: MyContactShare?
  /// 이 활동(과 이 활동의 시리즈)을 관련 활동으로 고른 활동들
  @State private var relating: RelatingActivitiesStore
  /// 쉬는 날(일정 카드에 보인다)
  @State private var holidays: [ActivityHoliday] = []
  private let summary: ActivitySummary?

  init(destination: ActivityDestination) {
    _store = State(initialValue: ActivityDetailStore(id: destination.id))
    _saving = State(initialValue: ActivitySaveModel(activityID: destination.id))
    _join = State(initialValue: JoinModel(activityID: destination.id))
    _teams = State(initialValue: TeamStore(activityID: destination.id))
    _timeline = State(initialValue: ActivityTimelineStore(activityID: destination.id))
    _timetable = State(initialValue: ActivityTimetableStore(activityID: destination.id))
    _curriculum = State(initialValue: CurriculumStore(activityID: destination.id))
    _relating = State(initialValue: .activity(destination.id))
    _pendingAssignmentID = State(initialValue: destination.assignmentID)
    summary = destination.summary
  }

  private var chosen: Set<String> { saving.chosen }

  /// 장소 칸이 일정마다 다른 장소를 모을 일정: 받은 타임라인의 활동 일정, 못 받았으면 활동의 해석된 활동 일정
  private func placeSchedules(_ activity: Activity) -> [ActivitySchedule] {
    if let current = timeline.timeline { return current.schedules }
    return activity.resolved(chosen).schedules.filter { $0.phase != .selection }
  }

  var body: some View {
    ZStack {
      list
        // 토스트는 떠 있는 버튼 위에 뜨도록 막대보다 안쪽에 붙인다
        .dearbyToast($toast, duration: .seconds(2.5))
        .dearbyFloatingBar {
          if case .loaded(let activity) = store.status, activity.joinMode != .external {
            JoinBar(
              activity: activity, model: join, saving: saving, teams: teams, toast: $toast
            ) {
              Task { await store.load(using: session) }
            }
          } else if let cta {
            DearbyBottomCTAButton(title: cta.title) { openURL(cta.url) }
          }
        }
      if case .notFound = store.status {
        ContentUnavailableView("찾을 수 없는 활동이에요", systemImage: "questionmark.folder")
          .background(Color(.screenBackground))
      }
      // 요약 없이 바로 열었다가(링크) 못 받았으면 보여 줄 것이 없어 화면 전체가 실패다
      if case .failed(let message) = store.status, head == nil {
        ContentUnavailableView {
          Label("활동을 불러오지 못했어요", systemImage: "wifi.exclamationmark")
        } description: {
          Text(message)
        } actions: {
          Button("다시 시도") { Task { await store.load(using: session) } }
            .buttonStyle(.dearby())
        }
        .background(Color(.screenBackground))
      }
    }
    .background(Color(.screenBackground))
    // 시안 ③: 제목 없이 유리 뒤로 가기(시스템)와 오른쪽 위 단추만 둔다
    .navigationTitle("")
    .navigationBarTitleDisplayMode(.inline)
    .toolbarVisibility(.hidden, for: .tabBar)
    .toolbar {
      // 이름을 알기 전에는 단추를 두지 않는다(빈 유리 알약이 먼저 뜨지 않게)
      if let head {
        ToolbarItem(placement: .topBarTrailing) {
          DetailShareLink(target: .activity(id: store.id), title: head.name)
        }
      }
    }
    .task {
      async let others: Void = relating.load(using: session)
      async let days = ScheduleChangesStore.holidays(activityID: store.id, using: session)
      await store.load(using: session)
      await others
      holidays = await days ?? holidays
    }
    // 로그인 · 로그아웃 · 계정 바뀜마다 내 기록을 다시 묻는다
    .task(id: session.userID) {
      async let alerted = RecruitmentAlert.isSet(activityID: store.id, using: session)
      async let progress: Void = timeline.load(using: session)
      async let table: Void = timetable.load(using: session)
      async let chapters: Void = curriculum.load(using: session)
      async let teamState: Void = teams.load(using: session)
      async let permissions: Void = join.loadPermissions(using: session)
      await saving.load(using: session)
      await table
      await chapters
      if let id = pendingAssignmentID, let assignment = curriculum.assignment(id) {
        pendingAssignmentID = nil
        openedAssignment = assignment
      }
      isAlerted = await alerted
      await progress
      await teamState
      await permissions
    }
    // 참가자 목록에서 돌아오면 켜고 끈 것을 줄에 반영한다(로그인 · 로그아웃 때도 이것이 다시 묻는다)
    .onAppear { Task { await loadContactShare() } }
    .onChange(of: session.userID) { Task { await loadContactShare() } }
    // 담거나 빼거나 구분을 바꾸면 내 진행 상태가 달라진다
    .onChange(of: saving.saveType) { Task { await timeline.load(using: session) } }
    .onChange(of: saving.chosen) {
      if saving.saveType != nil { Task { await timeline.load(using: session) } }
    }
    .sheet(item: $openedAssignment) { assignment in
      AssignmentSheet(
        assignment: curriculum.assignment(assignment.id) ?? assignment,
        chapterName: curriculum.chapters.first { $0.id == assignment.chapterId }?.name,
        store: curriculum, session: session)
    }
    .sheet(isPresented: $isChoosingTrack) {
      if let current = timeline.timeline {
        let activity: Activity? =
          if case .loaded(let activity) = store.status { activity } else { nil }
        TrackChoiceSheet(
          choice: current.trackChoice,
          capacities: activity.map(ActivityTimelineLabels.capacities) ?? [:],
          lockedGroupIDs: activity.map {
            ActivityTimelineLabels.lockedGroupIDs(current, activity: $0)
          }
            ?? []
        ) { trackIDs in
          Task { await timeline.pick(trackIDs, using: session) }
        }
      }
    }
    .onChange(of: saving.failure) { _, failure in
      if let failure { toast = failure }
    }
  }

  private var head: ActivityHead? {
    if case .loaded(let activity) = store.status { return ActivityHead(activity, chosen: chosen) }
    return summary.map(ActivityHead.init)
  }

  private var list: some View {
    let today = CalendarDay.today()
    let head = head
    let trackPicker = picker(head?.trackGroups ?? [])
    return List {
      Group {
        if let head {
          Section {
            ActivityHeadView(head: head, today: today, trackPicker: trackPicker) {
              program = PushedProgram(destination: ProgramDestination(head.program))
            }
            .listRowInsets(.dearbyRow)
            .listRowSeparator(.hidden)
            // 참여 방식(지원함을 둘지)은 상세 응답에만 있어 응답이 온 뒤에 그린다
            if case .loaded(let activity) = store.status {
              // 모집 예정이면 행동 줄에 "열리면 알림" 칸이 담기 칸 뒤에 나란히 놓인다(계약 "열리면 알림")
              saveRow(
                activity: activity, appliesOutside: activity.joinMode == .external,
                showsAlert: activity.recruitmentStatus == .upcoming,
                application: barlessApplication(activity))
            }
          }
        }
        switch store.status {
        case .loaded(let activity):
          // 선발 결과 묻기(시안 ㉖-b3): 발표가 지났는데 결과를 남기지 않았으면 일정 카드 위 첫 카드가 묻는다
          if let mine = saving.record, let question = StagePrompt.question(mine),
            !answers.isHidden(question)
          {
            StageQuestionCard(
              question: question, isBusy: saving.isBusy,
              answer: { passed in
                Task {
                  let option = passed ? question.passedOptionID : question.failedOptionID
                  if await saving.recordStage(
                    scheduleID: question.scheduleID, optionID: option, using: session)
                  {
                    await timeline.load(using: session)
                  }
                }
              },
              postpone: { answers.postpone(question) })
          }
          // 관련 활동은 이 활동이 무엇에 딸렸는지라 머리 바로 아래에 둔다
          if let related = activity.related {
            RelatedActivitySection(related: related)
          }
          switch timeline.status {
          case .loaded(let progress):
            ActivityTimelineSections(
              activity: activity, timeline: progress, holidays: holidays,
              assignments: curriculum.assignments, today: today,
              now: .now
            ) { isChoosingTrack = true }
          case .loading:
            Section {
              ProgressView()
                .frame(maxWidth: .infinity, minHeight: 120)
                .listRowSeparator(.hidden)
                .accessibilityLabel("일정 불러오는 중")
            }
            .listRowInsets(.dearbyRow)
          case .unavailable:
            EmptyView()
          }
          if timetable.hasItems, let table = timetable.timetable {
            timetableSection(table)
          }
          if let contactShare, contactShare.opensList {
            participantSection(contactShare, selfRecorded: activity.joinMode == .external)
          }
          // 수집한 활동(바깥 신청)도 팀 설정 없이 지원 전 팀을 꾸린다(서버 team.md "수집한 활동의 팀")
          TeamSection(
            activity: activity, store: teams, join: join, saving: saving,
            isParticipant: saving.record?.approvalStatus == .approved, toast: $toast)
          if curriculum.isLoaded, !curriculum.isEmpty {
            CurriculumSection(store: curriculum, schedules: activity.schedules) {
              openedAssignment = $0
            }
          }
          // 지원함에 담은 외부 활동: 선발 단계마다 본인이 합격 · 불합격을 남긴다(계약 "본인 기록")
          if activity.joinMode == .external, let mine = saving.record, mine.saveType == .applied,
            case let schedules = StageRecords.recordable(mine), !schedules.isEmpty
          {
            StageRecordSection(schedules: schedules, today: today, isBusy: saving.isBusy) {
              scheduleID, optionID in
              Task {
                if await saving.recordStage(
                  scheduleID: scheduleID, optionID: optionID, using: session)
                {
                  await timeline.load(using: session)
                }
              }
            }
          }
          if let mine = saving.record,
            case let canRecord = StageRecords.canRecordCompletion(
              mine, joinMode: activity.joinMode, programMode: activity.program.mode),
            canRecord || mine.completion != nil
          {
            CompletionSection(
              completion: mine.completion, canRecord: canRecord, isBusy: saving.isBusy
            ) { completed in
              Task { await saving.setCompleted(completed, using: session) }
            }
          }
          RelatingActivitiesSection(title: "이 활동과 이어진 활동", items: relating.items)
          ActivityDetailSections(
            activity: activity, resolved: activity.resolved(chosen), picker: trackPicker,
            today: today, showsSchedule: timeline.status == .unavailable,
            schedules: placeSchedules(activity))
          if cta != nil {
            Section {
              Text("자격과 최신 일정은 공식 사이트에서 확인해 주세요.")
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
                .listRowSeparator(.hidden)
            }
            .listRowInsets(.dearbyRow)
          }
        case .loading:
          Section {
            ProgressView()
              .frame(maxWidth: .infinity)
              .listRowSeparator(.hidden)
              .accessibilityLabel("불러오는 중")
          }
          .listRowInsets(.dearbyRow)
        case .failed(let message) where head != nil:
          Section {
            DearbyFailureRow(message: message) { Task { await store.load(using: session) } }
          }
        case .notFound, .failed:
          EmptyView()
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .navigationDestination(isPresented: $showsCalendarFeed) { CalendarSubscriptionView() }
    .navigationDestination(item: $program) { ProgramDetailView(destination: $0.destination) }
    .refreshable {
      async let activity: Void = store.load(using: session)
      async let mine: Void = saving.load(using: session)
      async let progress: Void = timeline.load(using: session)
      _ = await (activity, mine, progress)
    }
  }

  // MARK: 시간표

  /// 시간표 묶음: 항목 수(와 확정된 참가자면 담은 수)와 `시간표 보기 ›`
  private func timetableSection(_ table: ActivityTimetable) -> some View {
    let count = table.sections.reduce(0) { $0 + $1.items.count { !$0.isBreak } }
    let detail =
      table.participant && table.pickedCount > 0
      ? "항목 \(count)개 · 내가 담은 항목 \(table.pickedCount)개" : "항목 \(count)개"
    return DearbyListCard(title: "시간표") {
      NavigationLink(value: ActivityTimetableDestination(activityID: store.id)) {
        VStack(alignment: .leading, spacing: 2) {
          Text("시간표 보기")
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
          Text(detail)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  // MARK: 참가자 목록

  /// `참가자` 묶음(계약 02 "참가자 목록에서 공유"): 호스트가 켠 활동의 확정된 참가자에게만 보인다
  private func participantSection(_ share: MyContactShare, selfRecorded: Bool) -> some View {
    let detail =
      if share.closed {
        "목록이 닫혔어요"
      } else if share.shown {
        "목록에 내가 보여요"
      } else {
        "목록에 나 보이기가 꺼져 있어요"
      }
    return DearbyListCard(title: "참가자") {
      NavigationLink(
        value: ParticipantListDestination(activityID: store.id, selfRecorded: selfRecorded)
      ) {
        VStack(alignment: .leading, spacing: 2) {
          Text("참가자 목록")
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
          Text(detail)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        .accessibilityElement(children: .combine)
      }
    }
  }

  private func loadContactShare() async {
    let session = session
    guard session.userID != nil else {
      contactShare = nil
      return
    }
    do {
      contactShare = try await ContactListStore.myState(activityID: store.id, using: session)
    } catch is CancellationError {
    } catch {
      contactShare = nil
    }
  }

  // MARK: 캘린더 파일

  /// 파일로 받을 때 넘길 고른 트랙(일정 카드가 쓰는 타임라인의 선택. 아직 받기 전이면 없음)
  private var fileTrackIDs: [String] {
    if case .loaded(let progress) = timeline.status { progress.trackChoice.trackIds } else { [] }
  }

  /// 참가가 확정됐나(타임라인을 받기 전이면 모르니 막지 않고 서버가 판단한다)
  private var isFileConfirmed: Bool {
    if case .loaded(let progress) = timeline.status {
      ActivityTimelineLabels.isConfirmed(progress.selection)
    } else {
      true
    }
  }

  // MARK: 열리면 알림

  /// 걸거나 푼다. 로그아웃 상태면 로그인 시트를 거쳐 이어서 건다
  private func toggleAlert() {
    let session = session
    let id = store.id
    let next = !isAlerted
    openLogin {
      Task { @MainActor in
        isChangingAlert = true
        defer { isChangingAlert = false }
        do {
          try await RecruitmentAlert.set(next, activityID: id, using: session)
          isAlerted = next
          // 알림이 필요한 동작 직후라 이때 기기 알림 권한을 처음 묻는다
          if next { await PushCenter.shared.requestAuthorizationIfNeeded() }
        } catch SessionError.signedOut {
        } catch {
          toast = .failure(RecruitmentAlert.failureMessage(for: error))
        }
      }
    }
  }

  // MARK: 담기

  /// 행동 줄(시안 ③ ④): 담기 칸, 모집 예정이면 그 뒤에 "열리면 알림" 칸, 이어서 "캘린더 구독" · "파일로 받기" 칸(웹 · Android와 같은 차례).
  /// 칸은 같은 부품(`DearbyActionTile`)이고 두 칸씩 줄로 놓아(`DearbyTileGrid`) 폭을 똑같이 나누며 같은 줄 칸의 높이는 큰 칸에 맞춘다
  private func saveRow(
    activity: Activity, appliesOutside: Bool, showsAlert: Bool,
    application: ActivitySaveButton.BarlessApplication?
  ) -> some View {
    DearbyTileGrid(spacing: 10) {
      ActivitySaveButton(
        saveType: saving.saveType, appliesOutside: appliesOutside, isBusy: saving.isBusy,
        save: save, remove: requestRemoval, application: application)
      if showsAlert {
        RecruitmentAlertTile(isOn: isAlerted, isBusy: isChangingAlert, action: toggleAlert)
      }
      // 구독 화면은 로그인한 사람의 것이라 로그아웃 상태면 로그인 시트를 거친 뒤 그리로 간다(웹 · Android와 같다)
      CalendarSubscribeTile { openLogin { showsCalendarFeed = true } }
      CalendarFileTile(
        activityID: store.id, activityName: activity.name, trackIDs: fileTrackIDs,
        locked: activity.joinMode == .approval && !isFileConfirmed,
        onFailure: { toast = .failure($0) })
    }
    .padding(.top, 12)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
    .confirmationDialog("내 활동에서 뺄까요?", isPresented: $confirmsRemoval, titleVisibility: .visible) {
      Button("빼기", role: .destructive) { Task { await saving.remove(using: session) } }
    } message: {
      Text("남긴 선발 결과도 함께 지워져요. 다시 담아도 돌아오지 않아요")
    }
    .alert(
      saving.record?.approvalStatus == .pending ? "신청 취소" : "참여 취소",
      isPresented: $confirmsApplicationCancel
    ) {
      Button("돌아가기", role: .cancel) {}
      Button("취소하기", role: .destructive) { cancelApplication() }
    } message: {
      Text("취소하면 이 활동의 내 기록이 지워져요. 낸 지원서도 함께 지워져요")
    }
  }

  /// 참여 막대가 없는 사람(활동을 관리하는 개설자, `JoinBar`는 막대 대신 안내 한 줄)의 신청 기록: 막대에서 취소할 수 없으니 담기 메뉴가 안내하고
  /// 취소를 맡는다(웹 #292와 같다). 대기 · 확정(바로 참여)은 `신청 취소` · `참여 취소`(확인 알림창 → `DELETE /v1/my-activities/{id}` → 토스트, 서버가 막으면 그 문장),
  /// 거절은 `참여하지 못한 신청이에요`만, 팀으로 낸 신청은 취소를 팀 화면에서 한다. 막대가 있는 사람은 nil(담기 칸은 지금처럼 상태만 보인다)
  private func barlessApplication(_ activity: Activity) -> ActivitySaveButton.BarlessApplication? {
    guard activity.joinMode != .external, join.isHost, let record = saving.record,
      let status = record.approvalStatus
    else { return nil }
    switch status {
    case .rejected:
      return .init(note: "참여하지 못한 신청이에요", cancelTitle: nil) {}
    case .pending, .approved:
      if record.teamId != nil {
        return .init(note: "팀으로 지원한 활동이에요. 취소는 팀 화면에서 해요", cancelTitle: nil) {}
      }
      return .init(
        note: status == .pending
          ? "참여 신청한 활동이에요. 취소는 여기서 해요" : "참여가 확정된 활동이에요. 취소는 여기서 해요",
        cancelTitle: status == .pending ? "신청 취소" : "참여 취소"
      ) { confirmsApplicationCancel = true }
    case .unknown:
      return nil
    }
  }

  private func cancelApplication() {
    let message = saving.record?.approvalStatus == .pending ? "신청을 취소했어요" : "참여를 취소했어요"
    Task {
      await saving.remove(using: session)
      if saving.record == nil { toast = ToastMessage(message) }
    }
  }

  /// 로그인했으면 바로 담고, 아니면 로그인 시트를 거쳐 이어 담는다
  private func save(_ saveType: MySaveType) {
    let saving = saving
    let session = session
    if session.userID != nil {
      Task { await saving.save(saveType, using: session) }
    } else {
      openLogin { Task { await saving.saveAfterLogin(saveType, using: session) } }
    }
  }

  /// 선발 결과를 남긴 지원함은 다시 담아도 돌아오지 않으니 묻고, 아니면 바로 뺀다
  private func requestRemoval() {
    if saving.hasStageRecords {
      confirmsRemoval = true
    } else {
      Task { await saving.remove(using: session) }
    }
  }

  // MARK: 구분 고르기

  private func picker(_ groups: [ActivityTrackGroup<ActivityTrackSummary>]) -> ActivityTrackPicker {
    ActivityTrackPicker(groups: groups, chosen: chosen) { choice in
      let before = chosen
      let after =
        choice.map {
          before.subtracting($0.group.tracks.map(\.id)).union([$0.trackID])
        } ?? []
      // 요약만 있을 때(상세를 받기 전) 고르면 값이 아직 없어 알릴 것도 없다
      let message: String? =
        if let choice, case .loaded(let activity) = store.status,
          let track = choice.group.tracks.first(where: { $0.id == choice.trackID })
        {
          ActivityChoices.changeMessage(
            activity, from: before, to: after, basis: "\(track.name) \(choice.group.name)")
        } else {
          nil
        }
      // 담긴 활동은 기록을 바꾼 뒤에 알린다(실패하면 되돌아가고 실패 토스트가 뜬다)
      Task {
        if await saving.choose(after, using: session), let message {
          toast = ToastMessage(message)
        }
      }
    }
  }

  // MARK: 고정 버튼

  private struct CallToAction {
    let title: String
    let url: URL
  }

  /// 모집 중이면 `신청하러 가기`(신청 링크, 없으면 공식 안내), 아니면 `공식 안내 보기`. 열 링크가 없으면 버튼이 없다
  private var cta: CallToAction? {
    guard case .loaded(let activity) = store.status else { return nil }
    if activity.recruitmentStatus == .open,
      let url = URL.web(activity.applyUrl) ?? URL.web(activity.officialUrl)
    {
      return CallToAction(title: "신청하러 가기", url: url)
    }
    if let url = URL.web(activity.officialUrl) {
      return CallToAction(title: "공식 안내 보기", url: url)
    }
    return nil
  }
}
