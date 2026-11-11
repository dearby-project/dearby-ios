import SwiftUI

/// 연결해서 들어오는 GitHub · 디스코드 항목: 이름은 보여 주기만 하고 공개 여부만 바꾼다(`PATCH /v1/social-links/github`,
/// `PATCH /v1/contacts/discord`). 연결하기 · 끊기는 디스코드는 설정 › 계정, GitHub는 저장소 가져오기(프로젝트)와 함께 다룬다
struct ConnectedEntrySheet: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var model: ConnectedEntryModel

  init(service: ProfileService, item: ProfileEntryItem) {
    _model = State(initialValue: ConnectedEntryModel(service: service, item: item))
  }

  var body: some View {
    EntrySheetFrame(
      title: "\(model.service.label) 수정",
      saveTitle: "저장",
      hasChanges: model.hasChanges,
      canSave: model.hasChanges,
      isBusy: model.isWorking || profile.isUpdating,
      errorMessage: model.errorMessage,
      onSave: { await model.save(using: profile) { dismiss() } }
    ) {
      Section {
        Label {
          Text(model.name)
        } icon: {
          Image(model.service.logo)
            .resizable()
            .scaledToFit()
            .frame(width: 20, height: 20)
            .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(model.service.label) \(model.name)")
      } header: {
        Text(model.service.label)
      }
      PublicToggleSection(isPublic: $model.isPublic)
    }
    .onChange(of: model.isPublic) { model.errorMessage = nil }
  }
}
