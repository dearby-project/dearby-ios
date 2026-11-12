import SwiftUI

/// 프로필 수정의 프로젝트 묶음(시안 ㉙-u): 넣은 프로젝트 줄(내 프로필 탭과 같은 줄)과 맨 아래 `프로젝트 추가`.
/// 줄을 누르면 고치기 시트이고 밀면 지우기를 묻는다(되돌릴 수 없어 확인을 거친다). 20개에서는 추가 줄을 숨긴다.
/// 목록을 아직 못 받았으면 진행 표시, 못 받았으면 다시 불러오기를 보인다
struct ProjectEditSection: View {
  let status: ProjectsStore.Status
  @Binding var sheet: ProfileEditSheet?
  let onSwipeDelete: (Project) -> Void
  let reload: () -> Void

  var body: some View {
    Section {
      switch status {
      case .loaded(let projects):
        ForEach(projects) { project in
          Button {
            sheet = .project(project)
          } label: {
            ProjectRow(project: project)
          }
          .foregroundStyle(Color(.textPrimary))
          .accessibilityHint("프로젝트 고치기 시트를 열어요")
          .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
              onSwipeDelete(project)
            } label: {
              Label("지우기", systemImage: "trash")
            }
          }
        }
        if projects.count < ProjectLimits.projects {
          Button {
            sheet = .newProject
          } label: {
            Label("프로젝트 추가", systemImage: "plus.circle")
              .foregroundStyle(Color.accentColor)
              .frame(maxWidth: .infinity, alignment: .leading)
              .contentShape(.rect)
          }
        }
      case .failed:
        DearbyFailureRow(message: "프로젝트를 불러오지 못했어요", retryTitle: "다시 불러오기", retry: reload)
      case .unknown, .loading:
        ProgressView()
          .frame(maxWidth: .infinity)
          .accessibilityLabel("프로젝트를 불러오는 중")
      }
    } header: {
      Text("프로젝트")
    }
    .dearbyRowSurface()
  }
}
