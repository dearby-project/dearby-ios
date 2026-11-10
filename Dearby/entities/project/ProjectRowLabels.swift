import SwiftUI

/// 관련 앱 줄에 붙는 작은 글자 캡슐(시안 `출시` `직접 입력`). 회색 채움 대신 `출시`는 청록 옅은 바탕, `직접 입력`은 테두리만 쓴다
struct ProjectTag: View {
  enum Kind {
    case released, manual
  }

  let text: String
  let kind: Kind

  var body: some View {
    Text(text)
      .font(.dearby(.badge))
      .foregroundStyle(kind == .released ? Color.accentColor : Color(.textSecondary))
      .padding(.horizontal, 8)
      .padding(.vertical, 2)
      .background {
        switch kind {
        case .released: Capsule().fill(Color(.tealSoft))
        case .manual: Capsule().strokeBorder(Color(.divider), lineWidth: 1)
        }
      }
  }
}

/// 관련 앱 한 줄의 내용(시안 ㉙-u7 · ㉙-u9): 아이콘 · 이름 · 플랫폼 · 링크 종류 · 개발자, 오른쪽 캡슐. 화면 읽기는 하나로 묶어 읽는다
struct RelatedAppLabel: View {
  let app: RelatedApp
  var iconSize: CGFloat = 40

  var body: some View {
    HStack(spacing: 12) {
      RelatedAppIcon(app: app, size: iconSize)
      VStack(alignment: .leading, spacing: 2) {
        Text(app.name).font(.dearby(.innerTitle)).lineLimit(1)
        Text(ProjectLabels.appKind(app))
          .font(.dearby(.caption))
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
      }
      Spacer(minLength: 4)
      if app.released == true { ProjectTag(text: "출시", kind: .released) }
      if app.appSource == "LINK" { ProjectTag(text: "직접 입력", kind: .manual) }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(ProjectLabels.accessibilityName(of: app))
  }
}

/// GitHub 저장소 한 줄의 내용(시안 ㉙-u7): GitHub 로고 · `소유자/저장소`, 아래에 내 역할(서버가 정한 값)과 내 기여 수.
/// 폼에서는 세는 동안(`isCounting`) 숫자 자리에 진행 표시를, 세었는데 하나도 얻지 못했으면(`countFailed`) "세지 못함"을 보인다
struct RepositoryLabel: View {
  let repository: GitHubRepository
  var isCounting = false
  var countFailed = false
  @ScaledMetric private var logoSize: CGFloat = 22

  var body: some View {
    HStack(spacing: 12) {
      Image(.logoGitHub)
        .resizable()
        .scaledToFit()
        .frame(width: logoSize, height: logoSize)
        .foregroundStyle(.primary)
        .frame(width: 40)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        Text(repository.fullName).font(.dearby(.innerTitle)).lineLimit(1)
        if let role = ProjectLabels.role(of: repository) { caption(role) }
        if isCounting {
          HStack(spacing: 6) {
            ProgressView().controlSize(.mini)
            caption("기여 수를 세는 중")
          }
        } else if let contribution = ProjectLabels.contribution(of: repository) {
          caption(contribution)
        } else if countFailed {
          caption("세지 못함")
        }
      }
      Spacer(minLength: 0)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(ProjectLabels.accessibilityName(of: repository))
  }

  private func caption(_ text: String) -> some View {
    Text(text).font(.dearby(.caption)).foregroundStyle(Color(.textSecondary))
  }
}
