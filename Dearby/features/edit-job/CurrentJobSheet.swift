import SwiftUI

/// 시트 안에서 push하는 고르기 화면
private enum CurrentJobRoute: Hashable {
  case organization
  case job
  case rank
}

/// 현직업 시트(시안 "현직업 시트", 추가 · 고치기): 조직 · 직무 줄을 누르면 시트 안에서 고르기 화면이 열리고,
/// 아래에 (고치기면 왼쪽 휴지통과) `저장`. 시트에서 바로 저장하며 서버의 400(같은 조직 · 직무 두 번, 6개째)은 안내문을 그대로 보인다.
/// 조직을 다른 조직으로 바꾸면 직급은 비우고 직무는 둔다. 바뀐 게 있으면 쓸어 닫지 못하고 `취소`가 한 번 묻는다
struct CurrentJobSheet: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss
  @State private var model: CurrentJobSheetModel
  @State private var path: [CurrentJobRoute] = []
  @State private var detent: PresentationDetent = .medium
  @State private var isConfirmingClose = false
  @State private var isConfirmingDelete = false
  /// 누른 뒤 모델이 바쁨을 켜기 전의 한 틈에 또 눌리지 않게 한다
  @State private var isStarting = false

  init(job: CurrentJob?) {
    _model = State(initialValue: CurrentJobSheetModel(job: job))
  }

  private var isBusy: Bool { model.isWorking || profile.isUpdating || isStarting }

  var body: some View {
    NavigationStack(path: $path) {
      ScrollView {
        VStack(spacing: 12) {
          DearbyGroup {
            NavigationLink(value: CurrentJobRoute.organization) {
              DearbyValueRow(title: "조직", value: model.draft.organization?.name)
            }
            NavigationLink(value: CurrentJobRoute.job) {
              DearbyValueRow(title: "직무", value: model.draft.job?.name)
            }
            NavigationLink(value: CurrentJobRoute.rank) {
              DearbyValueRow(title: "직급", value: model.draft.rank?.name)
            }
          }
          .buttonStyle(.dearbyPress)
          if let message = model.errorMessage {
            Text(message)
              .dearbyText(.body)
              .foregroundStyle(Color(.danger))
              .frame(maxWidth: .infinity, alignment: .leading)
              .padding(.horizontal, 16)
          }
        }
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.top, 14)
      }
      .background(Color(.screenBackground))
      .dearbyLeadingTitle(model.isEditing ? "현직업 수정" : "현직업 추가")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button {
            if model.hasChanges { isConfirmingClose = true } else { dismiss() }
          } label: {
            DearbyToolbarLabel("취소")
          }
          .disabled(isBusy)
        }
        .sharedBackgroundVisibility(.hidden)
      }
      .safeAreaInset(edge: .bottom) { bottomBar }
      .navigationDestination(for: CurrentJobRoute.self) { route in
        switch route {
        case .organization:
          OrganizationPickerView(current: model.draft.organization) { organization in
            model.draft.setOrganization(organization)
            model.clearError()
            path.removeAll()
          }
        case .job:
          ClassificationPickerView(
            title: "직무", searchPrompt: "직무 검색",
            model: ClassificationPickerModel(
              kind: .job, selection: model.draft.job.map { [$0] } ?? [], limit: 1)
          ) { picked in
            model.draft.job = picked.first
            model.clearError()
            path.removeAll()
          }
        case .rank:
          RankPickerView(
            model: RankPickerModel(
              organizationID: model.draft.organization?.listedID, current: model.draft.rank)
          ) { picked in
            model.draft.rank = picked
            model.clearError()
            path.removeAll()
          }
        }
      }
    }
    .presentationDetents([.medium, .large], selection: $detent)
    .interactiveDismissDisabled(isBusy || model.hasChanges)
    .onChange(of: path) { detent = path.isEmpty ? .medium : .large }
    .confirmationDialog("저장하지 않고 닫을까요?", isPresented: $isConfirmingClose, titleVisibility: .visible)
    {
      Button("저장하지 않고 닫기", role: .destructive) { dismiss() }
    }
    .confirmationDialog("현직업을 지울까요?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
      Button("지우기", role: .destructive) {
        start { await model.remove(using: profile) { dismiss() } }
      }
    } message: {
      Text("프로필에서 빠져요. 다시 넣을 수 있어요")
    }
    .onChange(of: model.errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }

  /// 고치기면 왼쪽에 휴지통(52×52, 모서리 14), 오른쪽에 같은 높이 · 모서리의 `저장` / `추가` 버튼
  private var bottomBar: some View {
    HStack(spacing: 8) {
      if model.isEditing {
        Button {
          isConfirmingDelete = true
        } label: {
          Image(systemName: "trash")
            .font(.system(size: 22))
            .foregroundStyle(Color(.danger))
            .frame(width: 52, height: 52)
            .dearbyControlSurface(cornerRadius: DearbyRadius.cta)
        }
        .buttonStyle(.dearbyPress)
        .disabled(isBusy)
        .accessibilityLabel("현직업 지우기")
      }
      DearbyBottomCTAButton(
        title: model.isEditing ? "저장" : "추가", isEnabled: model.canSave && !isBusy,
        insetsToScreen: false
      ) {
        start { await model.save(using: profile) { dismiss() } }
      }
    }
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.bottom, 8)
  }

  private func start(_ work: @escaping () async -> Void) {
    isStarting = true
    Task {
      await work()
      isStarting = false
    }
  }
}
