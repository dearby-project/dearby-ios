import SwiftUI

/// 연결해서 들어오는 GitHub · 디스코드 항목: 이름은 보여 주기만 하고 공개 여부만 바꾼다(`PATCH /v1/social-links/github`,
/// `PATCH /v1/contacts/discord`). 연결하기 · 끊기는 디스코드는 설정 › 계정, GitHub는 저장소 가져오기(프로젝트)와 함께 다룬다
struct ConnectedEntrySheet: View {
  let service: ProfileService
  let name: String
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss

  @State private var savedPublic: Bool
  @State private var isPublic: Bool
  @State private var isWorking = false
  @State private var errorMessage: String?

  init(service: ProfileService, item: ProfileEntryItem) {
    self.service = service
    name = item.value
    _savedPublic = State(initialValue: item.isPublic)
    _isPublic = State(initialValue: item.isPublic)
  }

  var body: some View {
    EntrySheetFrame(
      title: "\(service.label) 수정",
      saveTitle: "저장",
      hasChanges: isPublic != savedPublic,
      canSave: isPublic != savedPublic,
      isBusy: isWorking || profile.isUpdating,
      errorMessage: errorMessage,
      onSave: { await save() }
    ) {
      Section {
        Label {
          Text(name)
        } icon: {
          Image(service.logo)
            .resizable()
            .scaledToFit()
            .frame(width: 20, height: 20)
            .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(service.label) \(name)")
      } header: {
        Text(service.label)
      }
      PublicToggleSection(isPublic: $isPublic)
    }
    .onChange(of: isPublic) { errorMessage = nil }
  }

  private func save() async {
    isWorking = true
    errorMessage = nil
    defer { isWorking = false }
    do {
      try await profile.setPublic(isPublic, of: service)
      dismiss()
    } catch SessionError.signedOut {
      dismiss()
    } catch {
      if ProfileSaveFailure.isProfileGone(error) {
        // 연결이 이미 없어졌다: 다시 불러와 줄을 맞추고 닫는다
        await profile.load()
        dismiss()
      } else {
        errorMessage = ProfileSaveFailure.message(for: error)
      }
    }
  }
}
