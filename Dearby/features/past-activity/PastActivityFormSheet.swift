import SwiftUI

/// 목록에 없는 지난 활동을 적는 시트(서버 participation.md "등록 요청과 개인 기록", 계약 05 "지난 활동 추가"의 2단계):
/// 활동 이름 · 조직(검색해 고르기 또는 직접 적기) · 종류 · 기간(시작 · 끝 달, 연 · 월 휠) · 링크(선택) · 수료 여부.
/// `original`이 nil이면 등록 요청을 만들고, 있으면 그 개인 기록을 고친다(맨 아래 지우기 줄). 적자마자 내 활동 기록에 `본인이 기록함`으로 보이고
/// 운영자가 활동에 이으면 그 활동의 참가 기록으로 바뀐다. 반려됐으면 반려 사유가 맨 위에 보인다.
/// 입력이 있으면 아래로 쓸어 닫지 못하고 취소가 한 번 묻는다(`EntrySheetFrame`)
struct PastActivityFormSheet: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  @State private var model: PastActivityFormModel
  @State private var expanded: PeriodField?
  @State private var isPickingOrganization = false
  @FocusState private var focus: Field?

  private enum PeriodField {
    case from, to
  }

  private enum Field {
    case name, url
  }

  init(original: PersonalRecordValue?) {
    _model = State(initialValue: PastActivityFormModel(original: original))
  }

  var body: some View {
    EntrySheetFrame(
      title: model.isEditing ? "지난 활동 수정" : "목록에 없는 활동 추가",
      saveTitle: model.isEditing ? "저장" : "추가",
      hasChanges: model.hasChanges,
      canSave: model.canSave,
      isBusy: model.isWorking,
      errorMessage: model.errorMessage,
      detents: [.large],
      delete: model.original.map { _ in
        EntryDeletion(title: "기록 지우기", message: "내 활동 기록에서 빠져요. 지운 기록은 되돌릴 수 없어요") {
          await model.remove(using: session) { dismiss() }
        }
      },
      onSave: { await model.save(using: session) { dismiss() } }
    ) {
      if let reason = rejectionNotice {
        Section {
          Text(reason).dearbyText(.body).foregroundStyle(Color(.textPrimary))
        } header: {
          Text("반려됐어요")
        } footer: {
          Text("고치면 다시 확인을 기다려요. 기록은 계속 내 활동에 남아요")
        }
      }
      nameSection
      organizationSection
      kindSection
      periodSection
      linkSection
      if model.draft.allowsCompletion {
        Section {
          Toggle("수료했어요", isOn: $model.draft.completed)
        } footer: {
          Text("수료는 본인이 기록한 것으로 남아요")
        }
      }
    }
    .onChange(of: model.draft.name) { model.fixName() }
    .onChange(of: model.draft.url) { model.fixURL() }
    .onAppear { if !model.isEditing { focus = .name } }
  }

  /// 반려된 기록이면 반려 사유(운영자가 적지 않았으면 안내 한 줄)
  private var rejectionNotice: String? {
    guard model.original?.requestStatus == .rejected else { return nil }
    return ActivityLabels.nonEmpty(model.original?.reason) ?? "운영자가 활동으로 만들지 않았어요"
  }

  // MARK: 이름 · 조직 · 종류

  private var nameSection: some View {
    Section {
      TextField("예: 코드잇 해커톤 2024", text: $model.draft.name)
        .focused($focus, equals: .name)
        .accessibilityLabel("활동 이름, 필수")
        .dearbyFieldRow()
    } header: {
      Text("활동 이름")
    }
  }

  private var organizationSection: some View {
    Section {
      Button {
        focus = nil
        isPickingOrganization = true
      } label: {
        HStack {
          Text(model.draft.organization?.name ?? "조직 고르기")
            .foregroundStyle(
              model.draft.organization == nil ? Color(.textSecondary) : Color(.textPrimary))
          Spacer()
          DearbyChevron()
        }
        .contentShape(.rect)
      }
      .accessibilityLabel("조직, 필수")
      .accessibilityValue(model.draft.organization?.name ?? "고르지 않음")
    } header: {
      Text("조직(주최)")
    } footer: {
      Text("목록에 없으면 검색창에 이름을 적어 직접 넣을 수 있어요")
    }
    .navigationDestination(isPresented: $isPickingOrganization) {
      OrganizationPickerView(current: model.draft.organization, prompt: "조직 이름 검색") {
        model.draft.organization = $0
        model.clearError()
        isPickingOrganization = false
      }
    }
  }

  private var kindSection: some View {
    Section {
      Picker("종류", selection: $model.draft.kind) {
        Text("고르기").tag(String?.none)
        ForEach(ProgramKind.choices, id: \.self) { kind in
          Text(ProgramKind.label(for: kind) ?? kind).tag(Optional(kind))
        }
      }
      .accessibilityLabel("종류, 필수")
    }
  }

  // MARK: 기간

  private var periodSection: some View {
    Section {
      periodRow("시작", value: model.draft.from, field: .from)
      if expanded == .from {
        wheel(selection: $model.draft.from, years: 1990...YearMonth.current().year, label: "시작")
      }
      Toggle("아직 하는 중", isOn: inProgress)
      if let to = model.draft.to {
        periodRow("끝", value: to, field: .to)
        if expanded == .to {
          wheel(
            selection: Binding(get: { model.draft.to ?? to }, set: { model.draft.to = $0 }),
            years: 1990...(YearMonth.current().year + 2), label: "끝")
        }
      }
    } header: {
      Text("기간")
    } footer: {
      if model.draft.startsInFuture() {
        Text("시작은 이번 달까지 고를 수 있어요").foregroundStyle(Color(.danger))
      } else if model.draft.isBackwards {
        Text("끝은 시작과 같은 달이거나 그 뒤여야 해요").foregroundStyle(Color(.danger))
      } else if model.draft.isTooLong() {
        Text("끝은 시작 뒤 2년 안으로 골라 주세요").foregroundStyle(Color(.danger))
      }
    }
  }

  private var inProgress: Binding<Bool> {
    Binding(
      get: { model.draft.to == nil },
      set: { isOn in
        animate {
          model.setInProgress(isOn)
          if expanded == .to { expanded = nil }
        }
      })
  }

  private func periodRow(_ title: String, value: YearMonth, field: PeriodField) -> some View {
    Button {
      focus = nil
      animate { expanded = expanded == field ? nil : field }
    } label: {
      HStack {
        Text(title).foregroundStyle(Color(.textPrimary))
        Spacer()
        Text(value.label)
          .foregroundStyle(expanded == field ? Color.accentColor : Color(.textSecondary))
      }
      .contentShape(.rect)
    }
    .accessibilityLabel(title)
    .accessibilityValue(value.label)
    .accessibilityHint(expanded == field ? "연도와 월 고르기를 접어요" : "연도와 월을 골라요")
  }

  private func wheel(selection: Binding<YearMonth>, years: ClosedRange<Int>, label: String)
    -> some View
  {
    YearMonthWheel(
      selection: selection, years: years, accessibilityLabel: "\(label) 연도와 월"
    )
    .frame(maxWidth: .infinity)
    .listRowInsets(EdgeInsets())
    .onChange(of: selection.wrappedValue) { model.clearError() }
  }

  /// 직접 넣는 전환은 0.25초이고 동작 줄이기를 켠 기기에서는 움직이지 않는다
  private func animate(_ change: () -> Void) {
    if reduceMotion {
      change()
    } else {
      withAnimation(.easeInOut(duration: 0.25), change)
    }
  }

  // MARK: 링크

  private var linkSection: some View {
    Section {
      TextField("https://", text: $model.draft.url)
        .focused($focus, equals: .url)
        .keyboardType(.URL)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .accessibilityLabel("링크, 선택")
        .dearbyFieldRow()
    } header: {
      Text("링크(선택)")
    } footer: {
      if !model.draft.isURLValid {
        Text("https로 시작하는 주소를 적어 주세요").foregroundStyle(Color(.danger))
      }
    }
  }
}
