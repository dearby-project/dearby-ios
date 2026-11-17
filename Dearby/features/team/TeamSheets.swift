import SwiftUI

/// 팀 만들기 · 고치기 시트: 이름(한 줄 30자) · 소개(300자, 선택). 보내기는 부르는 쪽이 하고 실패 문구를 돌려준다
struct TeamEditSheet: View {
  let title: String
  let saveTitle: String
  var initialName = ""
  var initialIntro = ""
  let onSave: (String, String) async -> String?

  @Environment(\.dismiss) private var dismiss
  @State private var name = ""
  @State private var intro = ""
  @State private var isBusy = false
  @State private var error: String?

  private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
  private var trimmedIntro: String { intro.trimmingCharacters(in: .whitespacesAndNewlines) }

  var body: some View {
    EntrySheetFrame(
      title: title, saveTitle: saveTitle,
      hasChanges: name != initialName || intro != initialIntro,
      canSave: !trimmedName.isEmpty && trimmedName.count <= 30 && trimmedIntro.count <= 300,
      isBusy: isBusy, errorMessage: error
    ) {
      isBusy = true
      defer { isBusy = false }
      error = await onSave(trimmedName, trimmedIntro)
      if error == nil { dismiss() }
    } content: {
      Section {
        TextField("팀 이름", text: $name)
          .onChange(of: name) { _, value in
            name = String(value.replacingOccurrences(of: "\n", with: " ").prefix(30))
          }
      } header: {
        DearbyListCaption("이름")
      }
      Section {
        TextField("팀 소개(선택)", text: $intro, axis: .vertical)
          .lineLimit(3...6)
          .onChange(of: intro) { _, value in intro = String(value.prefix(300)) }
      } header: {
        DearbyListCaption("소개")
      } footer: {
        DearbyListCaption("\(intro.count)/300")
      }
    }
    .onAppear {
      name = initialName
      intro = initialIntro
    }
  }
}

/// 초대할 사람 하나(연락처함의 받은 명함 · 활동 안 팀 찾기 목록에서)
struct TeamInvitee: Identifiable, Hashable {
  let id: String
  let handle: String?
  let userID: String?
  let name: String
  let detail: String?
}

/// 초대하기 시트: 사람 하나 고르기(또는 핸들 넣기) → 메시지(선택, 300자) → `초대하기`.
/// 지원 전 팀은 서로 연락처를 나눈 사람(받은 명함)만, 활동 안 팀은 같은 활동의 확정된 참가자(팀 찾기 목록)만 초대할 수 있다(계약 02 "팀 꾸리기")
struct TeamInviteSheet: View {
  let people: [TeamInvitee]
  /// 사람 목록 위의 안내
  let note: String
  /// 핸들을 직접 넣을 수 있다(지원 전 팀)
  var allowsHandle = true
  let onInvite: (TeamInvitee, String) async -> String?

  @Environment(\.dismiss) private var dismiss
  @State private var picked: TeamInvitee?
  @State private var handle = ""
  @State private var message = ""
  @State private var isBusy = false
  @State private var error: String?

  private var target: TeamInvitee? {
    if let picked { return picked }
    let typed = handle.trimmingCharacters(in: .whitespaces).trimmingPrefix("@").lowercased()
    guard allowsHandle, HandleRule.isValid(String(typed)) else { return nil }
    return TeamInvitee(
      id: "handle-\(typed)", handle: String(typed), userID: nil, name: "@\(typed)", detail: nil)
  }

  var body: some View {
    EntrySheetFrame(
      title: "팀원 초대하기", saveTitle: "초대하기", hasChanges: target != nil || !message.isEmpty,
      canSave: target != nil && message.count <= 300, isBusy: isBusy, errorMessage: error,
      detents: [.large]
    ) {
      guard let target else { return }
      isBusy = true
      defer { isBusy = false }
      error = await onInvite(target, message.trimmingCharacters(in: .whitespacesAndNewlines))
      if error == nil { dismiss() }
    } content: {
      Section {
        if people.isEmpty {
          Text("초대할 수 있는 사람이 아직 없어요")
            .foregroundStyle(Color(.textSecondary))
        }
        ForEach(people) { person in
          Button {
            picked = picked == person ? nil : person
          } label: {
            HStack(spacing: 12) {
              DearbyAvatar(name: person.name, imageURL: nil, diameter: 36, style: .headline)
              VStack(alignment: .leading, spacing: 1) {
                Text(person.name).dearbyText(.innerTitle).foregroundStyle(Color(.textPrimary))
                if let detail = person.detail {
                  Text(detail).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              DearbyRadio(isSelected: picked == person)
            }
            .contentShape(.rect)
          }
          .accessibilityAddTraits(picked == person ? .isSelected : [])
        }
      } header: {
        DearbyListCaption(note)
      }
      if allowsHandle {
        Section {
          TextField("@핸들", text: $handle)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onChange(of: handle) { _, value in if !value.isEmpty { picked = nil } }
        } header: {
          DearbyListCaption("핸들로 초대")
        }
      }
      Section {
        TextField("메시지(선택)", text: $message, axis: .vertical)
          .lineLimit(2...5)
          .onChange(of: message) { _, value in message = String(value.prefix(300)) }
      } header: {
        DearbyListCaption("메시지")
      } footer: {
        DearbyListCaption("받은 사람은 수락하거나 거절하면서 한 번 답할 수 있어요")
      }
    }
    .onAppear { if people.count == 1 { picked = people.first } }
  }
}

/// 받은 초대 · 합류 요청에 답하는 시트: 보낸 사람과 메시지 → 답 메시지(선택, 300자) → `거절` · `수락`
struct TeamAnswerSheet: View {
  let invitation: TeamInvitation
  let onAnswer: (Bool, String) async -> String?

  @Environment(\.dismiss) private var dismiss
  @State private var reply = ""
  @State private var isBusy = false
  @State private var error: String?

  private var title: String {
    invitation.isJoinRequest
      ? "\(invitation.sender.displayName)님이 \(invitation.team.name) 팀에 합류를 요청했어요"
      : "\(invitation.sender.displayName)님이 \(invitation.team.name) 팀에 초대했어요"
  }

  var body: some View {
    NavigationStack {
      Form {
        Group {
          Section {
            Text(title).dearbyText(.headline).foregroundStyle(Color(.textPrimary))
            if let message = invitation.message {
              Text(message).dearbyText(.body).foregroundStyle(Color(.textPrimary))
            }
          }
          Section {
            TextField("답 메시지(선택)", text: $reply, axis: .vertical)
              .lineLimit(2...5)
              .onChange(of: reply) { _, value in reply = String(value.prefix(300)) }
          } footer: {
            DearbyListCaption(
              invitation.isJoinRequest
                ? "수락하면 팀원이 돼요. 메시지는 한 번 주고받는 것으로 끝나요"
                : "수락하면 팀원이 되고 팀 화면에 내 이름이 보여요. 메시지는 한 번 주고받는 것으로 끝나요")
          }
          if let error {
            Section { Text(error).foregroundStyle(Color(.danger)) }
          }
        }
        .dearbyRowSurface()
      }
      .dearbyForm()
      .dearbyText(.body)
      .dearbyLeadingTitle(invitation.isJoinRequest ? "합류 요청" : "팀 초대")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button(role: .close) { dismiss() }.disabled(isBusy)
        }
        .sharedBackgroundVisibility(.hidden)
      }
      .safeAreaInset(edge: .bottom) {
        HStack(spacing: 10) {
          Button("거절") { answer(false) }
            .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
          Button("수락") { answer(true) }
            .buttonStyle(.dearby(size: .large, fillsWidth: true))
        }
        .disabled(isBusy)
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 8)
      }
    }
    .presentationDetents([.medium, .large])
    .interactiveDismissDisabled(isBusy)
  }

  private func answer(_ accept: Bool) {
    isBusy = true
    Task {
      defer { isBusy = false }
      error = await onAnswer(accept, reply.trimmingCharacters(in: .whitespacesAndNewlines))
      if error == nil { dismiss() }
    }
  }
}

/// 합류 요청 시트(활동 안 팀 꾸리기): 팀 이름 · 소개 → 메시지(선택, 300자) → `합류 요청`
struct TeamJoinRequestSheet: View {
  let team: Team
  let onSend: (String) async -> String?

  @Environment(\.dismiss) private var dismiss
  @State private var message = ""
  @State private var isBusy = false
  @State private var error: String?

  var body: some View {
    EntrySheetFrame(
      title: "\(team.name) 팀에 합류 요청", saveTitle: "합류 요청", hasChanges: !message.isEmpty,
      canSave: message.count <= 300, isBusy: isBusy, errorMessage: error
    ) {
      isBusy = true
      defer { isBusy = false }
      error = await onSend(message.trimmingCharacters(in: .whitespacesAndNewlines))
      if error == nil { dismiss() }
    } content: {
      if let intro = team.intro {
        Section { Text(intro) }
      }
      Section {
        TextField("메시지(선택)", text: $message, axis: .vertical)
          .lineLimit(2...5)
          .onChange(of: message) { _, value in message = String(value.prefix(300)) }
      } footer: {
        DearbyListCaption("팀장이 수락하면 팀원이 돼요. 참여는 그대로예요")
      }
    }
  }
}
