import SwiftUI

/// 과제 하나(시안 Assignment, 계약 02 "과제"): 챕터 · 제목 · 남은 날 · 상태 → 마감 · 기간 → 할 일 → 내는 방법 → 내가 낸 것 → 내기.
/// 링크는 3개까지(https), 메모는 500자. 마감 전에는 몇 번이든 다시 내고(`PUT /v1/assignment-submissions/{id}`) 거둘 수 있다(`DELETE`).
/// 마감이 지났고 늦은 제출을 받지 않으면 내기 칸이 없다. 409 `ASSIGNMENT_CLOSED` · `ASSIGNMENT_NOT_OPEN`은 아래에 알린다
struct AssignmentSheet: View {
  let assignment: ActivityAssignment
  let chapterName: String?
  let store: CurriculumStore
  let session: SessionStore
  @Environment(\.dismiss) private var dismiss
  @State private var links: [String]
  @State private var memo: String
  @State private var message: String?
  @State private var confirmsWithdraw = false

  private static let maxLinks = 3
  private static let maxMemo = 500

  init(
    assignment: ActivityAssignment, chapterName: String?, store: CurriculumStore,
    session: SessionStore
  ) {
    self.assignment = assignment
    self.chapterName = chapterName
    self.store = store
    self.session = session
    let submitted = assignment.submission?.links ?? []
    _links = State(initialValue: submitted.isEmpty ? [""] : submitted)
    _memo = State(initialValue: assignment.submission?.memo ?? "")
  }

  /// 지금 낼 수 있는지(열렸고, 마감 전이거나 늦은 제출을 받는다)
  private var isOpen: Bool {
    if let opens = assignment.opensDate, opens > .now { return false }
    return assignment.dueDate >= .now || assignment.acceptLate
  }

  private var cleanedLinks: [String] {
    links.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
  }

  private var invalidLink: Bool {
    cleanedLinks.contains { URL.web($0) == nil || !$0.lowercased().hasPrefix("https://") }
  }

  private var canSend: Bool {
    let memoText = memo.trimmingCharacters(in: .whitespacesAndNewlines)
    return (!cleanedLinks.isEmpty || !memoText.isEmpty) && !invalidLink
      && memo.count <= Self.maxMemo && !store.isSending
  }

  var body: some View {
    NavigationStack {
      Form {
        Group {
          Section {
            VStack(alignment: .leading, spacing: 6) {
              if let chapterName {
                Text(chapterName).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
              }
              Text(assignment.title)
                .dearbyText(.section)
                .foregroundStyle(Color(.textPrimary))
              HStack(spacing: 6) {
                if let dday = AssignmentLabels.dday(assignment) { DearbyBadge(dday) }
                if let status = AssignmentLabels.statusText(assignment.status) {
                  DearbyBadge(
                    status, kind: AssignmentLabels.isDone(assignment.status) ? .mint : .muted)
                }
              }
            }
            .accessibilityElement(children: .combine)
            labeled("마감", AssignmentLabels.dueText(assignment))
            if let opens = assignment.opensAt {
              labeled(
                "기간",
                "\(opens.day.text(.parenthesized, today: .today())) ~ \(assignment.dueAt.day.text(.parenthesized, today: .today()))"
              )
            }
          }
          if let description = ActivityLabels.nonEmpty(assignment.description) {
            Section {
              Text(description).dearbyText(.body).foregroundStyle(Color(.textPrimary))
            } header: {
              DearbyListCaption("할 일")
            }
          }
          if let how = ActivityLabels.nonEmpty(assignment.howToSubmit) {
            Section {
              Text(how).dearbyText(.body).foregroundStyle(Color(.textPrimary))
            } header: {
              DearbyListCaption("내는 방법")
            } footer: {
              DearbyListCaption(
                assignment.acceptLate
                  ? "마감 전에는 몇 번이든 다시 낼 수 있어요. 마감 뒤에 내면 늦게 냄으로 표시돼요. 낸 것은 호스트만 봐요"
                  : "마감 전에는 몇 번이든 다시 낼 수 있어요. 낸 것은 호스트만 봐요")
            }
          }
          if let submission = assignment.submission {
            Section {
              ForEach(submission.links, id: \.self) { link in
                if let url = URL.web(link) { DearbyLinkRow(title: link, url: url) }
              }
              if let memo = ActivityLabels.nonEmpty(submission.memo) {
                Text(memo).dearbyText(.body).foregroundStyle(Color(.textPrimary))
              }
            } header: {
              DearbyListCaption("내가 낸 것")
            } footer: {
              DearbyListCaption(
                "\(ActivityLabels.momentText(ActivityMomentText.moment(submission.submittedAt), today: .today()))에 냈어요"
                  + (submission.late ? " · 늦게 냄" : ""))
            }
          }
          if isOpen {
            Section {
              ForEach(links.indices, id: \.self) { index in
                TextField("https://", text: $links[index])
                  .keyboardType(.URL)
                  .textContentType(.URL)
                  .textInputAutocapitalization(.never)
                  .autocorrectionDisabled()
                  .accessibilityLabel("링크 \(index + 1)")
                  .dearbyFieldRow()
              }
              if links.count < Self.maxLinks {
                Button("링크 추가") { links.append("") }
              }
            } header: {
              DearbyListCaption(assignment.submission == nil ? "내기 · 링크(3개까지)" : "다시 내기 · 링크(3개까지)")
            } footer: {
              if invalidLink { DearbyListCaption("https로 시작하는 주소를 넣어 주세요") }
            }
            Section {
              TextField("메모", text: $memo, axis: .vertical)
                .lineLimit(3...8)
                .padding(.vertical, 8)
                .dearbyFieldRow()
            } header: {
              DearbyListCaption("메모")
            } footer: {
              DearbyListCaption("\(memo.count)/\(Self.maxMemo)")
            }
            if assignment.submission != nil {
              Section {
                Button("낸 것 거두기", role: .destructive) { confirmsWithdraw = true }
                  .disabled(store.isSending)
              }
            }
          } else if let opens = assignment.opensDate, opens > .now {
            Section {
              Text("아직 낼 수 있는 때가 아니에요").dearbyText(.body).foregroundStyle(Color(.textSecondary))
            }
          } else {
            Section {
              Text("마감이 지나 낼 수 없어요").dearbyText(.body).foregroundStyle(Color(.textSecondary))
            }
          }
          if let message {
            Section {
              Text(message).dearbyText(.caption).foregroundStyle(Color(.danger))
            }
          }
        }
        // 줄의 면도 화면 바탕(회색 채움 면을 쓰지 않는다)
        .dearbyRowSurface()
      }
      .dearbyForm()
      .navigationTitle("과제")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button(role: .close) { dismiss() }
        }
        .sharedBackgroundVisibility(.hidden)
        if isOpen {
          ToolbarItem(placement: .confirmationAction) {
            Button {
              Task { await send() }
            } label: {
              DearbyToolbarLabel(assignment.submission == nil ? "과제 내기" : "다시 내기")
            }
            .disabled(!canSend)
          }
          .sharedBackgroundVisibility(.hidden)
        }
      }
      .confirmationDialog("낸 것을 거둘까요?", isPresented: $confirmsWithdraw, titleVisibility: .visible) {
        Button("거두기", role: .destructive) { Task { await withdraw() } }
      } message: {
        Text("거두면 아직 안 낸 것으로 돌아가요")
      }
    }
  }

  private func labeled(_ label: String, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 10) {
      Text(label).dearbyText(.controlLabel).foregroundStyle(Color(.textPrimary))
      Text(value).dearbyText(.body).foregroundStyle(Color(.textSecondary))
    }
    .accessibilityElement(children: .combine)
  }

  private func send() async {
    message = nil
    let memoText = memo.trimmingCharacters(in: .whitespacesAndNewlines)
    do {
      try await store.submit(
        AssignmentSubmissionBody(links: cleanedLinks, memo: memoText.isEmpty ? nil : memoText),
        assignmentID: assignment.id, using: session)
      dismiss()
    } catch {
      message = CurriculumStore.failureMessage(for: error)
    }
  }

  private func withdraw() async {
    message = nil
    do {
      try await store.submit(nil, assignmentID: assignment.id, using: session)
      dismiss()
    } catch {
      message = CurriculumStore.failureMessage(for: error)
    }
  }
}

/// 낸 시각(`Date`)을 서울 날짜와 시각의 글로
private enum ActivityMomentText {
  static func moment(_ date: Date) -> ActivityMoment {
    let parts = CalendarDay.seoul.dateComponents([.hour, .minute], from: date)
    return ActivityMoment(
      day: .today(now: date),
      time: ClockTime(hour: parts.hour ?? 0, minute: parts.minute ?? 0))
  }
}
