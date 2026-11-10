import SwiftUI

/// 프로젝트 읽기 전용 상세(시안 ㉙-u7): 이름 · 기간 → 관련 앱 → GitHub 저장소.
/// 저장소 줄에는 서버가 GitHub 기록으로 정한 역할과 `확인됨`, 내 커밋 · PR · 이슈 수와 센 날이 보인다.
/// 만들기 · 고치기 · 지우기는 프로젝트 이슈가 더한다
struct ProjectDetailView: View {
  let project: Project

  var body: some View {
    List {
      Section {
        VStack(alignment: .leading, spacing: 4) {
          Text(project.name)
            .font(.dearby(.title))
            .accessibilityAddTraits(.isHeader)
          Text(ProjectLabels.period(from: project.from, to: project.to))
            .font(.dearby(.caption))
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
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .background(Color(.screenBackground))
    .navigationTitle("프로젝트")
    .navigationBarTitleDisplayMode(.inline)
    .toolbarVisibility(.hidden, for: .tabBar)
  }
}

private struct RelatedAppRow: View {
  let app: RelatedApp

  var body: some View {
    let content = HStack(spacing: 12) {
      RelatedAppIcon(app: app, size: 40)
      VStack(alignment: .leading, spacing: 2) {
        Text(app.name).font(.dearby(.innerTitle)).lineLimit(1)
        Text(ProjectLabels.appKind(app))
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
      }
    }
    row(content, url: URL.web(app.url))
  }
}

private struct RepositoryRow: View {
  let repository: GitHubRepository

  var body: some View {
    let content = VStack(alignment: .leading, spacing: 2) {
      Text(repository.fullName).font(.dearby(.innerTitle)).lineLimit(1)
      if let role = ProjectLabels.role(of: repository) {
        Text(role).font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
      }
      if let contribution = ProjectLabels.contribution(of: repository) {
        Text(contribution).font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
      }
    }
    row(content, url: URL(string: "https://github.com/\(repository.fullName)"))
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
      }
      .contentShape(.rect)
    }
    .foregroundStyle(.primary)
  } else {
    content
  }
}
