import SwiftUI

/// 지난 활동 추가(계약 05 "지난 활동 추가", 서버 participation.md): Dearby를 쓰기 전에 참여한 활동을 활동 기록에 넣는다.
/// 내 활동(참여 이력)의 `+`와 내 프로필 활동 탭의 `지난 활동 추가`로 들어온다.
/// 1단계 찾기: 검색(끝난 활동 · 지난 기수까지) → 결과 줄마다 `참여했어요` → 수료 여부를 묻고 `PUT …/attendance`(수집한 활동은 본인 기록, 호스트가 연 활동은 `확인 기다리는 중`).
/// 2단계 없으면 `목록에 없는 활동 추가`(`PastActivityFormSheet`) → 곧바로 내 활동 기록에 `본인이 기록함`으로 보인다.
/// 아래 `내가 요청한 활동`은 요청의 상태(확인 중 · 이어졌어요 · 반려 사유)를 보이고, 이어지기 전 요청은 누르면 고친다
struct PastActivityAddView: View {
  @Environment(SessionStore.self) private var session
  @State private var model = PastActivityAddModel()
  /// 내 기록(결과 줄의 `참여했어요` 상태를 정한다)
  @State private var mine = MyActivitiesStore(query: .history)
  @State private var form: FormTarget?
  @State private var completing: ActivitySummary?
  @State private var toast: ToastMessage?

  private enum FormTarget: Identifiable {
    case new
    case edit(PersonalRecordValue)

    var id: String {
      switch self {
      case .new: "new"
      case .edit(let value): value.id
      }
    }

    var original: PersonalRecordValue? {
      if case .edit(let value) = self { value } else { nil }
    }
  }

  var body: some View {
    List {
      Group {
        searchSections
        Section {
          Button {
            form = .new
          } label: {
            Label("목록에 없는 활동 추가", systemImage: "plus.circle")
              .dearbyText(.bodyLarge)
              .foregroundStyle(Color.accentColor)
              .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
              .contentShape(.rect)
          }
        } footer: {
          DearbyListCaption("찾는 활동이 없으면 직접 적어 주세요. 적자마자 내 활동 기록에 본인이 기록한 것으로 보여요")
        }
        requestsSection
      }
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("지난 활동 추가")
    .dearbyToast($toast)
    .searchable(
      text: $model.query, placement: .navigationBarDrawer(displayMode: .always),
      prompt: "활동 · 기수 검색"
    )
    .task(id: model.trimmedQuery) { await model.search(using: session) }
    .task(id: session.userID) {
      async let requests: Void = model.loadRequests(using: session)
      await mine.load(using: session)
      await requests
    }
    .sheet(
      item: $form,
      onDismiss: {
        Task {
          async let requests: Void = model.loadRequests(using: session)
          await mine.load(using: session)
          await requests
        }
      }
    ) { target in
      PastActivityFormSheet(original: target.original)
    }
    .confirmationDialog(
      completing?.name ?? "", isPresented: completingBinding, titleVisibility: .visible,
      presenting: completing
    ) { activity in
      Button("수료했어요") { attend(activity, completed: true) }
      Button("수료는 못 했어요") { attend(activity, completed: false) }
    } message: { _ in
      Text("수료까지 마쳤는지 골라 주세요. 본인이 기록한 것으로 남아요")
    }
  }

  private var completingBinding: Binding<Bool> {
    Binding(get: { completing != nil }, set: { if !$0 { completing = nil } })
  }

  // MARK: 검색

  @ViewBuilder
  private var searchSections: some View {
    switch model.status {
    case .idle:
      Section {
        DearbyEmptyLine(text: "참여했던 활동을 찾아보세요", systemImage: "magnifyingglass")
        Text("끝난 활동과 지난 기수도 찾을 수 있어요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .frame(maxWidth: .infinity)
          .listRowSeparator(.hidden)
      }
    case .searching where model.results.isEmpty:
      Section {
        ProgressView()
          .frame(maxWidth: .infinity)
          .listRowSeparator(.hidden)
          .accessibilityLabel("찾는 중")
      }
    case .loaded where model.results.isEmpty:
      Section {
        DearbyEmptyLine(text: "찾는 활동이 없어요", systemImage: "text.magnifyingglass")
      }
    case .failed:
      Section {
        DearbyFailureRow(message: "활동을 찾지 못했어요. 잠시 뒤 다시 시도해 주세요", centered: true) {
          Task { await model.search(using: session) }
        }
      }
    case .searching, .loaded:
      Section {
        ForEach(model.results) { activity in
          let record = mine.items.first { $0.activityId == activity.id }
          PastActivityResultRow(
            activity: activity, attendance: PastActivityAddModel.attendance(of: record),
            isBusy: model.busy.contains(activity.id),
            attend: { attendTapped(activity) },
            withdraw: { if let record { withdraw(activity, record) } }
          )
          .listRowInsets(.dearbyRow)
          .onAppear {
            if activity.id == model.results.last?.id {
              Task { await model.loadMore(using: session) }
            }
          }
        }
      } header: {
        DearbyListCaption("참여했던 활동에 참여했어요를 눌러 주세요")
      }
    }
  }

  // MARK: 내 등록 요청

  @ViewBuilder
  private var requestsSection: some View {
    if !model.requests.isEmpty {
      Section {
        ForEach(model.requests) { request in
          if request.status == .linked {
            PastActivityRequestRow(request: request)
          } else {
            Button {
              form = .edit(request.record)
            } label: {
              PastActivityRequestRow(request: request)
            }
            .accessibilityHint("눌러서 고치거나 지워요")
          }
        }
      } header: {
        DearbyListCaption("내가 요청한 활동")
      }
    }
  }

  // MARK: 동작

  /// 이벤트에는 수료가 없어(서버 409 `NOT_PROGRAM`) 묻지 않고 바로 남긴다. 그 밖은 수료 여부를 묻는다
  private func attendTapped(_ activity: ActivitySummary) {
    if activity.program.mode == "EVENT" {
      attend(activity, completed: false)
    } else {
      completing = activity
    }
  }

  private func attend(_ activity: ActivitySummary, completed: Bool) {
    Task {
      if let message = await model.attend(
        activity, completed: completed, store: mine, using: session)
      {
        toast = ToastMessage(message)
      } else {
        let awaiting = mine.items.first { $0.activityId == activity.id }?.isAwaitingConfirmation
        toast = ToastMessage(awaiting == true ? "주최 측에 확인을 요청했어요" : "활동 기록에 남겼어요")
      }
    }
  }

  private func withdraw(_ activity: ActivitySummary, _ record: MyActivity) {
    Task {
      if let message = await model.withdraw(activity, record: record, store: mine, using: session) {
        toast = ToastMessage(message)
      }
    }
  }
}

#Preview {
  NavigationStack {
    PastActivityAddView()
  }
  .environment(SessionStore())
}
