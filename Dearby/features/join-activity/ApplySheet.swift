import SwiftUI

/// 신청 시트가 하는 일
enum ApplySheetPurpose: Hashable {
  /// 처음 신청 · 거절 뒤 다시 신청: 트랙과 지원서를 함께 낸다
  case apply
  /// 대기 중인 신청의 답 고치기(트랙은 그대로)
  case revise
  /// 모집 마감 전 고른 트랙 바꾸기(답은 그대로, 계약 02 "지원할 때 고른 트랙은 모집 마감 전까지 지원자가 바꿀 수 있습니다")
  case changeTracks
}

/// 앱 참여 신청 시트(웹 JoinBar의 확인 시트 · 지원서 시트와 같은 글): 위에서부터 묶음이 쌓인다.
/// 트랙(지원할 때 고르는 구분마다 하나, 정원 줄 · 정원이 찬 트랙은 못 고름) → 지원서 질문(칸마다 답과 그 칸의 문제) → 보이는 범위 안내 → `신청`.
/// 팀으로 지원하기가 생기면 트랙 묶음과 지원서 사이에 묶음 하나를 더 넣는다(`extraSections`)
struct ApplySheet<Extra: View>: View {
  let activity: Activity
  let purpose: ApplySheetPurpose
  let model: JoinModel
  /// 신청을 보낸다(트랙 id들, 보낼 답 · nil이면 낸 답 그대로). 성공하면 시트를 닫는다
  let submit: ([String], [AnswerBody]?) async -> Bool
  @ViewBuilder var extraSections: Extra
  /// 지금 고른 구분(내 기록). 지원할 때 고르지 않는 구분(배정 등)의 것은 바꾸지 않고 그대로 다시 보낸다
  private let chosen: Set<String>

  @Environment(\.dismiss) private var dismiss
  /// 구분 id → 고른 항목 id
  @State private var picked: [String: String]
  @State private var drafts: [String: AnswerDraft]
  /// 한 번 보내 본 뒤에만 칸의 문제를 보인다
  @State private var tried = false

  init(
    activity: Activity, purpose: ApplySheetPurpose, model: JoinModel, chosen: Set<String>,
    answers: [SubmittedAnswer],
    submit: @escaping ([String], [AnswerBody]?) async -> Bool,
    @ViewBuilder extraSections: () -> Extra = { EmptyView() }
  ) {
    self.activity = activity
    self.purpose = purpose
    self.model = model
    self.submit = submit
    self.chosen = chosen
    self.extraSections = extraSections()
    _picked = State(
      initialValue: Dictionary(
        uniqueKeysWithValues: activity.trackGroups.filter(\.isChosenOnApply).compactMap { group in
          group.tracks.first { chosen.contains($0.id) }.map { (group.id, $0.id) }
        }))
    _drafts = State(
      initialValue: Dictionary(
        uniqueKeysWithValues: (model.questions ?? []).map { question in
          (question.id, AnswerDraft(answers.first { $0.questionId == question.id }))
        }))
  }

  private var groups: [ActivityTrackGroup<ActivityTrack>] {
    purpose == .revise ? [] : activity.trackGroups.filter(\.isChosenOnApply)
  }

  private var questions: [ApplicationQuestion] {
    purpose == .changeTracks ? [] : (model.questions ?? [])
  }

  private var title: String {
    switch purpose {
    case .revise: "지원서 고치기"
    case .changeTracks: "트랙 바꾸기"
    case .apply:
      if !questions.isEmpty {
        "지원서"
      } else {
        activity.joinMode == .instant ? "참여할까요" : "참여를 신청할까요"
      }
    }
  }

  private var actionTitle: String {
    switch purpose {
    case .revise, .changeTracks: "저장"
    case .apply: activity.joinMode == .instant ? "참여" : "신청"
    }
  }

  var body: some View {
    NavigationStack {
      List {
        Group {
          ForEach(groups) { group in
            trackSection(group)
          }
          extraSections
          ForEach(questions) { question in
            questionSection(question)
          }
          Section {
            VStack(alignment: .leading, spacing: 8) {
              Text(
                questions.isEmpty && purpose != .revise
                  ? "개설자에게 이름 · 핸들 · 사진이 보여요" : "개설자에게 이름 · 핸들 · 사진과 답이 보여요"
              )
              .dearbyText(.body)
              .foregroundStyle(Color(.textSecondary))
              if let failure = model.failure {
                Text(failure)
                  .dearbyText(.caption)
                  .foregroundStyle(Color(.danger))
                  .accessibilityAddTraits(.updatesFrequently)
              }
            }
            .listRowSeparator(.hidden)
          }
        }
        .listRowInsets(.dearbyRow)
        .dearbyRowSurface()
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .scrollDismissesKeyboard(.interactively)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle(title)
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button(role: .close) { dismiss() }
        }
        .sharedBackgroundVisibility(.hidden)
      }
      .dearbyBottomCTA(model.isApplying ? "보내는 중" : actionTitle, isEnabled: !model.isApplying) {
        send()
      }
      .onChange(of: model.failure) { _, failure in
        if let failure { UIAccessibility.post(notification: .announcement, argument: failure) }
      }
    }
    .presentationDetents(questions.isEmpty && groups.count <= 1 ? [.medium, .large] : [.large])
    .interactiveDismissDisabled(model.isApplying)
  }

  // MARK: 트랙

  private func trackSection(_ group: ActivityTrackGroup<ActivityTrack>) -> some View {
    Section {
      ForEach(group.tracks) { track in
        // 서버가 찼다고 준 트랙(`full`)과 신청해 보니 찬 트랙(409). 지금 내 트랙은 그대로 둘 수 있다
        let isFull =
          model.fullTrackIDs.contains(track.id)
          || (track.full == true && !chosen.contains(track.id))
        let isSelected = picked[group.id] == track.id
        Button {
          picked[group.id] = track.id
        } label: {
          HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
              Text(track.name)
                .dearbyText(.bodyLarge)
                .foregroundStyle(Color(isFull ? .textSecondary : .textPrimary))
              if isFull {
                Text("정원이 찼어요")
                  .dearbyText(.caption)
                  .foregroundStyle(Color(.danger))
              } else if let capacity = ActivityTimelineLabels.capacityText(track.capacity) {
                Text(capacity)
                  .dearbyText(.caption)
                  .foregroundStyle(Color(.textSecondary))
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            DearbyRadio(isSelected: isSelected)
          }
          .frame(minHeight: 44)
          .contentShape(.rect)
        }
        .disabled(isFull)
        .listRowBackground(Color(isSelected ? .mintSolid : .screenBackground))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    } header: {
      HStack(spacing: 6) {
        DearbyListCaption(group.name)
        if tried, picked[group.id] == nil {
          Text("골라 주세요").dearbyText(.caption).foregroundStyle(Color(.danger))
        }
      }
    }
  }

  // MARK: 지원서

  private func questionSection(_ question: ApplicationQuestion) -> some View {
    let draft = Binding(
      get: { drafts[question.id] ?? AnswerDraft() },
      set: { drafts[question.id] = $0 })
    let problem =
      model.fieldErrors[question.id]
      ?? (tried ? ApplicationText.problem(question, draft.wrappedValue) : nil)
    return Section {
      if let description = question.description {
        Text(description)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .listRowSeparator(.hidden)
      }
      AnswerField(question: question, draft: draft)
      if let problem {
        Text(problem)
          .dearbyText(.caption)
          .foregroundStyle(Color(.danger))
          .listRowSeparator(.hidden)
      }
    } header: {
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(question.title)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        if question.required {
          Text("필수").dearbyText(.caption).foregroundStyle(Color.accentColor)
        }
      }
      .padding(.top, 8)
    }
  }

  private func send() {
    tried = true
    model.resetErrors()
    guard groups.allSatisfy({ picked[$0.id] != nil }),
      questions.allSatisfy({ ApplicationText.problem($0, drafts[$0.id] ?? AnswerDraft()) == nil })
    else { return }
    // 신청 요청의 trackIds는 통째로 바뀌므로 지원할 때 고르지 않는 구분(배정 등)의 것과, 답 고치기에서는 지금 트랙을 그대로 싣는다
    let trackIDs = activity.trackGroups.compactMap { group in
      group.isChosenOnApply && purpose != .revise
        ? picked[group.id] : group.tracks.first { chosen.contains($0.id) }?.id
    }
    let answers: [AnswerBody]? =
      purpose == .changeTracks ? nil : ApplicationText.body(questions, drafts)
    Task {
      if await submit(trackIDs, answers) { dismiss() }
    }
  }
}

/// 질문 하나의 답 칸: 짧은 답 한 줄, 긴 답 여러 줄, 하나 고르기 라디오 줄, 여러 개 고르기 체크 줄, 링크 `https://`
private struct AnswerField: View {
  let question: ApplicationQuestion
  @Binding var draft: AnswerDraft

  var body: some View {
    switch question.kind {
    case .singleChoice, .multipleChoice:
      ForEach(question.options, id: \.self) { option in
        let isSelected = draft.choices.contains(option)
        Button {
          if question.kind == .singleChoice {
            draft.choices = isSelected ? [] : [option]
          } else if isSelected {
            draft.choices.removeAll { $0 == option }
          } else {
            draft.choices.append(option)
          }
        } label: {
          HStack(spacing: 12) {
            Text(option)
              .dearbyText(.bodyLarge)
              .foregroundStyle(Color(.textPrimary))
              .frame(maxWidth: .infinity, alignment: .leading)
            if question.kind == .singleChoice {
              DearbyRadio(isSelected: isSelected)
            } else {
              DearbyCheck(isSelected: isSelected)
            }
          }
          .frame(minHeight: 44)
          .contentShape(.rect)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    case .longText:
      TextField("답", text: $draft.text, axis: .vertical)
        .lineLimit(3...8)
        .dearbyText(.bodyLarge)
        .accessibilityLabel(question.title)
    case .link:
      TextField("https://", text: $draft.text)
        .keyboardType(.URL)
        .textContentType(.URL)
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .dearbyText(.bodyLarge)
        .accessibilityLabel(question.title)
    case .shortText:
      TextField("답", text: $draft.text)
        .dearbyText(.bodyLarge)
        .accessibilityLabel(question.title)
    }
  }
}
