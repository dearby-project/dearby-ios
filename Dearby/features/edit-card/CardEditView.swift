import SwiftUI

/// 명함 만들기 · 고치기(내 명함 관리에서 push): 이름 → 기본 명함 → 담을 프로필 항목 고르기 → 지우기.
/// 항목 줄은 프로필 수정과 같은 묶음(기본 · 직업 · 연락처 · SNS · 링크)에 활동 기록 · 프로젝트가 이어지고, 지금 프로필에 값이 없는 항목은 고를 수 없다.
/// 명함은 사본이 아니라서 프로필에서 값을 고치면 이 명함을 받은 사람에게도 고친 값이 보인다.
/// 편집 화면이라 뒤로 가기 대신 `취소 | 완료`를 둔다(프로필 수정과 같다). `original`이 nil이면 만들기다
struct CardEditView: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(ProjectsStore.self) private var projects
  @Environment(CardsStore.self) private var cards
  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss

  @State private var model: CardEditModel
  @State private var isConfirmingCancel = false
  @State private var isConfirmingDelete = false

  init(original: ProfileCard?) {
    _model = State(initialValue: CardEditModel(original: original))
  }

  private var sections: [CardItemSection] {
    guard let me = profile.status.loadedProfile else { return [] }
    return CardItemCatalog.sections(profile: me, projects: projects.projects)
  }

  private var isBusy: Bool { model.isWorking || cards.isUpdating }
  /// 지울 때 옮겨 줄 수 있는 내 다른 명함
  private var others: [ProfileCard] { cards.cards.filter { $0.id != model.original?.id } }

  var body: some View {
    @Bindable var model = model
    List {
      Section {
        TextField("예: 업무용", text: $model.name)
          .accessibilityLabel("명함 이름, 필수")
          .dearbyFieldRow()
      } header: {
        DearbyListCaption("이름 *")
      } footer: {
        DearbyListCaption("이름은 본인만 봐요")
      }
      .dearbyRowSurface()

      Section {
        Toggle("기본 명함", isOn: $model.isDefault)
          .disabled(model.original?.isDefault == true)
      } footer: {
        DearbyListCaption(
          model.original?.isDefault == true
            ? "다른 명함을 기본으로 정하면 바뀌어요" : "따로 고르지 않았을 때 건네는 명함이에요")
      }
      .dearbyRowSurface()

      if profile.status.loadedProfile == nil {
        Section { ProgressView().frame(maxWidth: .infinity) }.dearbyRowSurface()
      }
      ForEach(sections) { section in
        Section {
          ForEach(section.options) { option in
            optionRow(option)
          }
        } header: {
          DearbyListCaption(section.title)
        }
        .dearbyRowSurface()
      }
      Section {
      } footer: {
        DearbyListCaption("프로필에서 값을 고치면 이 명함을 받은 사람에게도 고친 값이 보여요. 항목을 빼면 상대 화면에서 사라져요")
      }

      if let original = model.original, !original.isDefault {
        Section {
          Button(role: .destructive) {
            isConfirmingDelete = true
          } label: {
            Text("명함 지우기").frame(maxWidth: .infinity)
          }
        }
        .dearbyRowSurface()
      }
    }
    .dearbyInsetList()
    .disabled(isBusy)
    .overlay {
      if isBusy { ProgressView() }
    }
    .dearbyLeadingTitle(model.original == nil ? "명함 만들기" : "명함 수정")
    .toolbarVisibility(.hidden, for: .tabBar)
    .navigationBarBackButtonHidden(true)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button {
          if model.isDirty { isConfirmingCancel = true } else { dismiss() }
        } label: {
          DearbyToolbarLabel("취소")
        }
        .disabled(isBusy)
      }
      .sharedBackgroundVisibility(.hidden)
      ToolbarItem(placement: .confirmationAction) {
        Button {
          model.save(sections: sections, using: cards) { dismiss() }
        } label: {
          DearbyToolbarLabel("완료")
        }
        .disabled(!model.canSave || isBusy)
      }
      .sharedBackgroundVisibility(.hidden)
    }
    .confirmationDialog(
      "수정한 내용을 저장하지 않고 닫을까요?", isPresented: $isConfirmingCancel, titleVisibility: .visible
    ) {
      Button("저장하지 않고 닫기", role: .destructive) { dismiss() }
    }
    .confirmationDialog("명함을 지울까요?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
      Button("지우기", role: .destructive) {
        model.delete(choice: .none, using: cards) { dismiss() }
      }
    } message: {
      Text("지운 명함은 되돌릴 수 없어요")
    }
    .confirmationDialog(
      "이 명함을 받은 사람이 있어요", isPresented: $model.isChoosingReplacement, titleVisibility: .visible
    ) {
      ForEach(others) { card in
        Button("\(card.name) 명함으로 바꾸고 지우기") {
          model.delete(choice: .moveTo(card.id), using: cards) { dismiss() }
        }
      }
      Button("거두고 지우기", role: .destructive) {
        model.delete(choice: .revoke, using: cards) { dismiss() }
      }
    } message: {
      Text("받은 사람들에게 무엇을 보일지 골라 주세요. 덜 담긴 명함으로 바꾸거나 거두면 상대 화면에서 항목이 사라져요. 거두면 공개 프로필만 보여요")
    }
    .alert("저장하지 못했어요", isPresented: failureBinding, presenting: model.failure) { _ in
      Button("확인", role: .cancel) {}
    } message: {
      Text($0)
    }
    .onChange(of: model.name) { model.fixName() }
    .task {
      if case .loaded = projects.status {} else { await projects.load() }
    }
    .onChange(of: session.userID) { _, userID in
      if userID == nil { dismiss() }
    }
  }

  private func optionRow(_ option: CardItemOption) -> some View {
    let isSelected = model.isSelected(option)
    return Button {
      model.toggle(option)
    } label: {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 1) {
          Text(option.title)
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(1)
          if let detail = option.detail {
            Text(detail)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .lineLimit(2)
          }
        }
        Spacer(minLength: 8)
        DearbyCheck(isSelected: isSelected)
      }
      .contentShape(.rect)
    }
    .disabled(!option.isAvailable && !isSelected)
    .opacity(option.isAvailable || isSelected ? 1 : 0.5)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
    .accessibilityHint(option.isAvailable ? "명함에 담거나 빼요" : "프로필에 값을 넣으면 담을 수 있어요")
  }

  private var failureBinding: Binding<Bool> {
    Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })
  }
}
