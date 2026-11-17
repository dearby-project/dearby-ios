import SwiftUI

extension EnvironmentValues {
  /// 프로필 만들기 시트를 연다(시트는 루트에 하나)
  @Entry var openCreateProfile = PresentAction {}
}

/// 처음 프로필 만들기: 핸들과 이름만 받고 나머지는 프로필 수정에서 넣는다(서버 profile.md "만들기").
/// 핸들 입력은 `HandleFieldSection`이 맡는다.
/// "나중에"나 아래로 쓸기로 닫는다. 만들면 닫힌다.
struct CreateProfileSheet: View {
  @Environment(SessionStore.self) private var session
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var model = CreateProfileModel()

  var body: some View {
    NavigationStack {
      Form {
        HandleFieldSection(handle: $model.handle, check: $model.check)

        Section {
          TextField("이름", text: $model.name)
            .textContentType(.name)
            .dearbyFieldRow()
        } header: {
          Text("이름 *")
        } footer: {
          if let errorMessage = model.errorMessage {
            Text(errorMessage).foregroundStyle(Color(.danger))
          }
        }
        .dearbyRowSurface()
      }
      .dearbyForm()
      .dearbyText(.body)
      .dearbyLeadingTitle("프로필 만들기")
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button {
            dismiss()
          } label: {
            DearbyToolbarLabel("나중에")
          }.disabled(model.isCreating)
        }
        .sharedBackgroundVisibility(.hidden)
      }
      .dearbyBottomCTA("만들기", isEnabled: model.canCreate) {
        Task { await model.create(using: profile) { dismiss() } }
      }
    }
    .interactiveDismissDisabled(model.isCreating)
    .onChange(of: model.name) { model.fixName() }
    .onChange(of: model.errorMessage) { _, message in
      if let message { AccessibilityNotification.Announcement(message).post() }
    }
    .task { await model.prefillName(using: session) }
  }
}
