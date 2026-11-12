import SwiftUI

/// `List` 안에 놓는 내 프로젝트 묶음(시안 ㉙-u0): 행은 이름 · 작업 기간, 오른쪽에 관련 앱 아이콘 3개까지와 GitHub 저장소 수.
/// 행을 누르면 읽기 전용 상세로 간다. 활동 · 팔로우 분할 전환은 서버 API가 생기면 더한다
struct ProjectListSection: View {
  let status: ProjectsStore.Status
  let reload: () -> Void

  var body: some View {
    // 프로젝트가 없으면 묶음 자체를 그리지 않는다(이 화면에는 추가 버튼이 없어 빈 상태 글을 두지 않는다)
    if case .loaded(let projects) = status, projects.isEmpty {
      EmptyView()
    } else {
      content
    }
  }

  private var content: some View {
    Section("프로젝트") {
      switch status {
      case .loaded(let projects):
        ForEach(projects) { project in
          NavigationLink {
            ProjectDetailView(project: project)
          } label: {
            ProjectRow(project: project)
          }
        }
      case .failed:
        DearbyFailureRow(message: "프로젝트를 불러오지 못했어요", retryTitle: "다시 불러오기", retry: reload)
      case .unknown, .loading:
        ProgressView()
          .frame(maxWidth: .infinity)
      }
    }
  }
}

/// 프로젝트 한 줄(내 프로필 탭과 프로필 수정이 함께 쓴다)
struct ProjectRow: View {
  let project: Project

  private static let maxAppIcons = 3

  var body: some View {
    HStack(spacing: 10) {
      VStack(alignment: .leading, spacing: 2) {
        Text(project.name).font(.dearby(.innerTitle)).lineLimit(1)
        Text(ProjectLabels.period(from: project.from, to: project.to))
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
      }
      Spacer(minLength: 0)
      HStack(spacing: 4) {
        ForEach(Array(project.relatedApps.prefix(Self.maxAppIcons).enumerated()), id: \.offset) {
          RelatedAppIcon(app: $1, size: 26)
        }
      }
      if !project.gitHubRepositories.isEmpty {
        Label {
          Text("\(project.gitHubRepositories.count)")
        } icon: {
          Image(.logoGitHub).resizable().scaledToFit().frame(width: 13, height: 13)
        }
        .font(.dearby(.caption))
        .foregroundStyle(Color(.textSecondary))
        .accessibilityLabel("GitHub 저장소 \(project.gitHubRepositories.count)개")
      }
    }
    .accessibilityElement(children: .combine)
  }
}
