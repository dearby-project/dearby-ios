import SwiftUI

/// 프로젝트 읽기 전용 상세(시안 ㉙-u7): 이름 · 기간 → 관련 앱 → GitHub 저장소.
/// 저장소 줄에는 서버가 GitHub 기록으로 정한 역할과 `확인됨`, 내 커밋 · PR · 이슈 수와 센 날이 보인다.
/// 만들기 · 고치기 · 지우기는 프로필 수정의 프로젝트 묶음에서 한다(시안 ㉙-u)
struct ProjectDetailView: View {
  let project: Project

  var body: some View {
    List {
      Group {
        Section {
          VStack(alignment: .leading, spacing: 4) {
            Text(project.name)
              .dearbyText(.title)
              .accessibilityAddTraits(.isHeader)
            Text(ProjectLabels.period(from: project.from, to: project.to))
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
          }
          .accessibilityElement(children: .combine)
          .listRowSeparator(.hidden)
        }
        if !project.relatedApps.isEmpty {
          Section("관련 앱") {
            ForEach(Array(project.relatedApps.enumerated()), id: \.offset) { _, app in
              RelatedAppRow(app: app)
            }
          }
        }
        if !project.gitHubRepositories.isEmpty {
          Section("GitHub 저장소") {
            ForEach(project.gitHubRepositories, id: \.fullName) { repository in
              RepositoryRow(repository: repository)
            }
          }
        }
      }
      // 줄의 면도 화면 바탕색이다(시스템 기본은 다크에서 순검정이라 바탕과 어긋난다)
      .dearbyRowSurface()
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("프로젝트")
    .toolbarVisibility(.hidden, for: .tabBar)
  }
}

private struct RelatedAppRow: View {
  let app: RelatedApp

  var body: some View {
    row(RelatedAppLabel(app: app), url: URL.web(app.url))
  }
}

private struct RepositoryRow: View {
  let repository: GitHubRepository

  var body: some View {
    row(
      RepositoryLabel(repository: repository),
      url: URL(string: "https://github.com/\(repository.fullName)"))
  }
}

/// 주소가 있으면 바깥 링크 줄(`Link`, 시스템 방식으로 연다), 없으면 글만
@ViewBuilder
private func row(_ content: some View, url: URL?) -> some View {
  if let url {
    Link(destination: url) {
      HStack {
        content
        Spacer(minLength: 0)
        Image(systemName: "arrow.up.right")
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
      }
      .contentShape(.rect)
    }
    .foregroundStyle(.primary)
  } else {
    content
  }
}
