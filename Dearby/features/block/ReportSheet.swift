import SwiftUI

/// 신고 시트(웹 docs/flows/cards.md "신고와 차단"과 같은 글): 안내 → 까닭 하나(라디오 줄) → 자세한 내용(선택, 기타면 필수, 500자) → `신고하기`.
/// 보내는 동안은 닫히지 않는다. 되면 `onSent`(부르는 쪽이 토스트와 "차단도 할까요"를 잇는다).
/// `target.message`가 있으면 사람 대신 그 사람이 보낸 팀 초대 · 합류 요청 메시지를 신고한다(서버 report.md "팀 초대")
struct ReportSheet: View {
  let target: BlockTarget
  let onSent: () -> Void

  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  @State private var reason: ReportReason?
  @State private var detail = ""
  @State private var isSending = false
  @State private var failure: String?

  private var trimmed: String { detail.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var isTooLong: Bool { trimmed.count > ReportText.detailLimit }
  private var canSend: Bool {
    reason != nil && !(reason == .other && trimmed.isEmpty) && !isTooLong && !isSending
  }

  private var intro: String {
    guard target.message != nil else {
      return "@\(target.handle) 님을 신고하는 까닭을 골라 주세요. 운영팀이 살펴봐요"
    }
    return "\(target.name)님이 보낸 메시지를 신고하는 까닭을 골라 주세요. 운영팀이 메시지를 함께 살펴봐요"
  }

  var body: some View {
    NavigationStack {
      List {
        Group {
          Section {
            Text(intro)
              .dearbyText(.body)
              .foregroundStyle(Color(.textSecondary))
              .listRowSeparator(.hidden)
          }
          Section {
            ForEach(ReportReason.allCases) { item in
              let isSelected = reason == item
              Button {
                reason = item
              } label: {
                HStack(spacing: 12) {
                  Text(item.label)
                    .dearbyText(.bodyLarge)
                    .foregroundStyle(Color(.textPrimary))
                    .frame(maxWidth: .infinity, alignment: .leading)
                  DearbyRadio(isSelected: isSelected)
                }
                .frame(minHeight: 44)
                .contentShape(.rect)
              }
              .listRowBackground(Color(isSelected ? .mintSolid : .screenBackground))
              .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
          } header: {
            DearbyListCaption("까닭")
          }
          Section {
            TextField(
              reason == .other ? "자세한 내용" : "자세한 내용(선택)", text: $detail, axis: .vertical
            )
            .lineLimit(3...6)
            .dearbyText(.bodyLarge)
            if isTooLong {
              Text("\(ReportText.detailLimit)자까지 쓸 수 있어요")
                .dearbyText(.caption)
                .foregroundStyle(Color(.danger))
            }
            if let failure {
              Text(failure)
                .dearbyText(.caption)
                .foregroundStyle(Color(.danger))
                .listRowSeparator(.hidden)
            }
          } header: {
            DearbyListCaption(reason == .other ? "자세한 내용" : "자세한 내용(선택)")
          }
        }
        .listRowInsets(.dearbyRow)
        .dearbyRowSurface()
      }
      .listStyle(.plain)
      .scrollContentBackground(.hidden)
      .scrollDismissesKeyboard(.interactively)
      .background(Color(.screenBackground))
      .dearbyLeadingTitle(target.message == nil ? "신고하기" : "메시지 신고하기")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button(role: .close) { dismiss() }
            .disabled(isSending)
        }
        .sharedBackgroundVisibility(.hidden)
      }
      .dearbyBottomCTA(isSending ? "보내는 중" : "신고하기", isEnabled: canSend) { send() }
      .onChange(of: failure) { _, failure in
        if let failure { UIAccessibility.post(notification: .announcement, argument: failure) }
      }
    }
    .presentationDetents([.large])
    .interactiveDismissDisabled(isSending || !trimmed.isEmpty)
  }

  private func send() {
    guard let reason, canSend else { return }
    isSending = true
    failure = nil
    Task {
      defer { isSending = false }
      let problem =
        if let message = target.message {
          await ReportText.sendInvitation(
            message.invitationID, reason: reason, detail: detail, using: session)
        } else {
          await ReportText.send(
            handle: target.handle, reason: reason, detail: detail, using: session)
        }
      if let message = problem {
        failure = message
      } else {
        dismiss()
        onSent()
      }
    }
  }
}
