import SwiftUI

/// 핸들 바꾸기(시안 ㉗-c2): 입력 + 형식 안내 한 줄 + 변경. 바꾸면 바로 저장하고 닫는다.
/// 옛 핸들은 바로 풀리고 옛 웹 주소는 이어지지 않는다(서버 profile.md "핸들 바꾸기")
struct ChangeHandleSheet: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var model: ChangeHandleModel

  init(current: String) {
    _model = State(initialValue: ChangeHandleModel(current: current))
  }

  var body: some View {
    NavigationStack {
      Form {
        HandleFieldSection(handle: $model.handle, check: $model.check, current: model.current)
        if let errorMessage = model.errorMessage {
          Section { Text(errorMessage).dearbyText(.body).foregroundStyle(Color(.danger)) }
            .dearbyRowSurface()
        }
      }
      .dearbyForm()
      .dearbyText(.body)
      .dearbyLeadingTitle("핸들 바꾸기")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button {
            dismiss()
          } label: {
            DearbyToolbarLabel("취소")
          }.disabled(model.isSaving)
        }
        .sharedBackgroundVisibility(.hidden)
      }
      .dearbyBottomCTA("변경", isEnabled: model.canSave) {
        Task { await model.save(using: profile) { dismiss() } }
      }
    }
    .presentationDetents([.medium])
    .interactiveDismissDisabled(model.isSaving)
    .onChange(of: model.handle) { model.errorMessage = nil }
    .onChange(of: model.errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
  }
}
