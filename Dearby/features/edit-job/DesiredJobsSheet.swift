import SwiftUI

/// 희망 직무 시트: 직무 나무에서 5개까지 체크하고 `고르기`로 통째로 저장한다(체크를 풀면 빠진다).
/// 조상과 자손을 함께 골라도 막지 않는다(서버가 저장할 때 자손만 남기므로 응답 목록을 그대로 그린다)
struct DesiredJobsSheet: View {
  @Environment(MyProfileStore.self) private var profile
  @Environment(\.dismiss) private var dismiss
  let model: ProfileJobModel
  @State private var picker: ClassificationPickerModel

  init(model: ProfileJobModel, selection: [ClassificationRef]) {
    self.model = model
    _picker = State(
      initialValue: ClassificationPickerModel(
        kind: .job, selection: selection, limit: ProfileLimits.desiredJobs))
  }

  var body: some View {
    NavigationStack {
      ClassificationPickerView(title: "희망 직무", searchPrompt: "직무 검색", model: picker) { picked in
        model.saveDesired(picked.map(\.id), using: profile) { dismiss() }
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button {
            dismiss()
          } label: {
            DearbyToolbarLabel("취소")
          }
          .disabled(model.isSaving)
        }
        .sharedBackgroundVisibility(.hidden)
      }
    }
    // 시트가 떠 있는 동안에는 아래 화면의 알림이 뜨지 못하므로 시트에서 직접 알린다
    .alert(
      "저장하지 못했어요",
      isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } }),
      presenting: model.failure
    ) { _ in
      Button("확인", role: .cancel) {}
    } message: {
      Text($0)
    }
    .presentationDetents([.large])
    .interactiveDismissDisabled(model.isSaving || picker.hasChanges)
    .disabled(model.isSaving)
  }
}
