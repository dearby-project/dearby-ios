import SwiftUI

/// 관련 앱 한 줄의 내용(시안 ㉙-u7 · ㉙-u9): 아이콘 · 이름 · 플랫폼 · 링크 종류 · 개발자, 오른쪽 캡슐. 화면 읽기는 하나로 묶어 읽는다
struct RelatedAppLabel: View {
  let app: RelatedApp
  var iconSize: CGFloat = 40

  var body: some View {
    HStack(spacing: 12) {
      RelatedAppIcon(app: app, size: iconSize)
      VStack(alignment: .leading, spacing: 2) {
        Text(app.name).dearbyText(.innerTitle).lineLimit(1)
        Text(ProjectLabels.appKind(app))
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
      }
      Spacer(minLength: 4)
      if app.released == true { DearbyBadge("출시", kind: .mint) }
      if app.appSource == "LINK" { DearbyBadge("직접 입력", kind: .muted) }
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
        Text(repository.fullName).dearbyText(.innerTitle).lineLimit(1)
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
    Text(text).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
  }
}
