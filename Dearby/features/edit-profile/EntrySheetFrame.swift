import SwiftUI

/// 시트 맨 아래 지우기 줄의 제목과 동작
struct EntryDeletion {
  let title: String
  let action: () async -> Void
}

/// 프로필 항목 시트의 틀(연락처 · SNS · 링크 · 연결 항목이 함께 쓴다): 제목, 취소, 아래 CTA, 저장 오류, 지우기 줄.
/// 입력이 바뀌었으면 아래로 쓸어 닫지 못하고 "취소"가 한 번 묻는다(설정의 문의 시트와 같다). 지우기는 한 번 더 묻는다.
/// 저장 · 지우기는 부르는 쪽이 하고(성공하면 `dismiss()`), 이 틀은 모양과 막기만 맡는다
struct EntrySheetFrame<Content: View>: View {
  let title: String
  let saveTitle: String
  /// 입력이 처음과 다르다 = 쓸어 닫기를 막고 취소가 묻는다
  let hasChanges: Bool
  let canSave: Bool
  let isBusy: Bool
  let errorMessage: String?
  /// 있으면 폼 맨 아래에 빨간 지우기 줄(제목과 지우는 동작)을 둔다. 고치기에서만 넘긴다
  var delete: EntryDeletion?
  let onSave: () async -> Void
  @ViewBuilder let content: Content

  @Environment(\.dismiss) private var dismiss
  @State private var isConfirmingClose = false
  @State private var isConfirmingDelete = false
  /// 누른 뒤 부르는 쪽이 바쁨을 켜기 전의 한 틈에 또 눌리지 않게 한다
  @State private var isStarting = false

  var body: some View {
    NavigationStack {
      Form {
        content
        if let errorMessage {
          Section { Text(errorMessage).foregroundStyle(Color(.danger)) }
        }
        if let delete {
          Section {
            Button(role: .destructive) {
              isConfirmingDelete = true
            } label: {
              Text(delete.title).frame(maxWidth: .infinity)
            }
            .disabled(isBusy)
          }
        }
      }
      .font(.dearby(.body))
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("취소") {
            if hasChanges { isConfirmingClose = true } else { dismiss() }
          }
          .disabled(isBusy)
        }
      }
      .dearbyBottomCTA(saveTitle, isEnabled: canSave && !isBusy && !isStarting) {
        isStarting = true
        Task {
          await onSave()
          isStarting = false
        }
      }
      .confirmationDialog(
        "저장하지 않고 닫을까요?", isPresented: $isConfirmingClose, titleVisibility: .visible
      ) {
        Button("저장하지 않고 닫기", role: .destructive) { dismiss() }
      }
      .confirmationDialog(
        delete?.title ?? "", isPresented: $isConfirmingDelete, titleVisibility: .visible
      ) {
        Button("지우기", role: .destructive) {
          Task { await delete?.action() }
        }
      } message: {
        Text("프로필에서 빠져요. 다시 넣을 수 있어요")
      }
    }
    .presentationDetents([.medium, .large])
    .interactiveDismissDisabled(isBusy || hasChanges)
    .onChange(of: errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }
}

/// 공개 여부 한 줄과 안내(시안에는 없고 웹 시트의 "공개" 줄을 iOS 스위치로 옮겼다).
/// 새로 넣은 항목은 꺼진 채 시작한다. 안내는 CTA가 있는 시트라 둔다
struct PublicToggleSection: View {
  @Binding var isPublic: Bool
  var note: String?

  var body: some View {
    Section {
      Toggle("공개", isOn: $isPublic)
    } footer: {
      VStack(alignment: .leading, spacing: 4) {
        Text("끄면 명함을 주지 않은 사람에게는 보이지 않아요")
        if let note { Text(note) }
      }
    }
  }
}
