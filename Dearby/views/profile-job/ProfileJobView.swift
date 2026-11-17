import SwiftUI

/// 열려 있는 시트
private enum ProfileJobSheet: Identifiable {
  /// 현직업을 고친다(`nil`이면 새로 더한다). 연 때의 줄을 들고 있어 다른 곳에서 바뀌어도 시트가 비지 않는다
  case currentJob(CurrentJob?)
  case desired

  var id: String {
    switch self {
    case .currentJob(let job): "current-\(job?.id ?? "new")"
    case .desired: "desired"
    }
  }
}

/// 직업 화면(시안 "직업", 프로필 수정의 `직업` 줄에서 push): 지금 상태(메뉴) → 현직업 → 희망 직무 → 공개.
/// 고를 때마다 바로 저장한다(프로필 수정의 `완료`와 따로). 현직업은 줄을 누르면 시트, 무직이면 현직업 묶음을 숨긴다.
/// 무직으로 바꿀 때 현직업이 있으면 한 번 묻고 함께 지운다(서버 규칙). 직업이 하나도 없으면 공개 줄을 숨긴다(서버가 늘 끈다)
struct ProfileJobView: View {
  @Environment(MyProfileStore.self) private var store
  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  @State private var model = ProfileJobModel()
  @State private var sheet: ProfileJobSheet?
  @State private var isConfirmingUnemployed = false

  var body: some View {
    Group {
      if case .loaded(let me) = store.status {
        content(me)
      } else {
        ProgressView()
      }
    }
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("직업")
    .toolbarVisibility(.hidden, for: .tabBar)
    .alert("저장하지 못했어요", isPresented: failureBinding, presenting: model.failure) { _ in
      Button("확인", role: .cancel) {}
    } message: {
      Text($0)
    }
    .sheet(item: $sheet) { sheet in
      switch sheet {
      case .currentJob(let job):
        CurrentJobSheet(job: job)
      case .desired:
        DesiredJobsSheet(
          model: model, selection: store.status.loadedProfile?.desiredJobs ?? [])
      }
    }
    // 프로필이 사라졌거나 로그아웃으로 세션이 끝나면 고칠 것이 없으니 닫는다
    .onChange(of: store.status) { _, status in
      if status == .missing { dismiss() }
    }
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
  }

  private func content(_ me: MyProfile) -> some View {
    let isBusy = model.isSaving || store.isUpdating
    return ScrollView {
      VStack(spacing: 0) {
        statusGroup(me)
        if me.knownEmploymentStatus != .unemployed { currentJobsGroup(me) }
        desiredGroup(me)
        if me.hasJobValues { publicGroup(me) }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 40)
    }
    .disabled(isBusy)
    .overlay {
      if isBusy { ProgressView() }
    }
    .confirmationDialog(
      "무직으로 바꿀까요?", isPresented: $isConfirmingUnemployed, titleVisibility: .visible
    ) {
      Button("무직으로 바꾸기", role: .destructive) {
        model.chooseStatus(.unemployed, clearingJobs: true, using: store)
      }
    } message: {
      Text("현직업 \(me.currentJobs.count)개가 함께 지워져요")
    }
  }

  // MARK: 지금 상태

  private func statusGroup(_ me: MyProfile) -> some View {
    DearbyGroup {
      Menu {
        Picker("지금 상태", selection: statusBinding(me)) {
          ForEach(EmploymentStatus.pickerOrder, id: \.self) { status in
            Text(status.label).tag(Optional(status))
          }
          Text("선택 안 함").tag(Optional<EmploymentStatus>.none)
        }
      } label: {
        DearbyGroupRow {
          Text("지금 상태")
            .dearbyText(.body)
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(1)
        } trailing: {
          Text(me.knownEmploymentStatus?.label ?? "선택 안 함")
            .dearbyText(.body)
            .foregroundStyle(Color(.textSecondary))
            .lineLimit(1)
          Image(systemName: "chevron.up.chevron.down")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("지금 상태 \(me.knownEmploymentStatus?.label ?? "선택 안 함")")
      }
      .buttonStyle(.dearbyPress)
      DearbyGroupRow {
        Text("구직 중")
          .dearbyText(.body)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(1)
      } trailing: {
        Toggle(
          "구직 중",
          isOn: Binding(
            get: { me.isJobSeeking }, set: { model.setSeeking($0, using: store) })
        )
        .labelsHidden()
      }
    }
    .padding(.top, 8)
  }

  /// 메뉴에서 고른 값. 무직 확인에서 취소하면 저장된 값(프로필)이 그대로라 선택이 이전 값으로 남는다
  private func statusBinding(_ me: MyProfile) -> Binding<EmploymentStatus?> {
    Binding(
      get: { me.knownEmploymentStatus },
      set: { status in
        guard status != me.knownEmploymentStatus else { return }
        if status == .unemployed, !me.currentJobs.isEmpty {
          isConfirmingUnemployed = true
        } else {
          model.chooseStatus(status, clearingJobs: false, using: store)
        }
      })
  }

  // MARK: 현직업

  private func currentJobsGroup(_ me: MyProfile) -> some View {
    VStack(spacing: 0) {
      DearbyGroupTitle("현직업")
      DearbyGroup {
        ForEach(me.currentJobs) { job in
          Button {
            sheet = .currentJob(job)
          } label: {
            DearbyTitledRow(
              prefix: ProfileJobText.chainPrefix(ancestors: job.organization.ancestors.map(\.name)),
              title: job.organization.name, detail: ProfileJobText.detail(of: job),
              showsChevron: true)
          }
          .buttonStyle(.dearbyPress)
          .accessibilityHint("현직업 수정 시트를 열어요")
        }
        if me.currentJobs.count < ProfileLimits.currentJobs {
          Button {
            sheet = .currentJob(nil)
          } label: {
            DearbyAddRow(title: "현직업 추가")
          }
          .buttonStyle(.dearbyPress)
        }
      }
    }
  }

  // MARK: 희망 직무

  private func desiredGroup(_ me: MyProfile) -> some View {
    VStack(spacing: 0) {
      DearbyGroupTitle("희망 직무")
      DearbyGroup {
        ForEach(me.desiredJobs) { job in
          DearbyTitledRow(
            title: job.name,
            detail: job.ancestors.isEmpty ? nil : job.ancestors.map(\.name).joined(separator: " › ")
          )
        }
        Button {
          sheet = .desired
        } label: {
          DearbyAddRow(
            title: me.desiredJobs.count < ProfileLimits.desiredJobs ? "희망 직무 추가" : "희망 직무 고치기")
        }
        .buttonStyle(.dearbyPress)
        .accessibilityHint("희망 직무 시트를 열어요")
      }
    }
  }

  // MARK: 공개

  private func publicGroup(_ me: MyProfile) -> some View {
    DearbyGroup {
      DearbyGroupRow {
        Text("공개")
          .dearbyText(.body)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(1)
      } trailing: {
        Toggle(
          "공개",
          isOn: Binding(
            get: { me.jobPublic }, set: { model.setPublic($0, using: store) })
        )
        .labelsHidden()
      }
    }
    .padding(.top, 22)
  }

  /// 시트가 떠 있으면 시트가 알린다(아래 화면의 알림은 시트 위에 뜨지 못한다)
  private var failureBinding: Binding<Bool> {
    Binding(
      get: { model.failure != nil && sheet == nil }, set: { if !$0 { model.failure = nil } })
  }
}
