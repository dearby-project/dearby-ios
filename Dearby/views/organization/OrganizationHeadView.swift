import SwiftUI

/// 조직 화면의 머리(시안 ⑦): 배너(브랜드 색, 조직에는 커버가 없다) → 배너에 걸친 로고 → 이름 → 조직 경로 줄 → 개수 줄.
/// 경로 줄은 최상위부터 현재 조직까지(`삼성 › 삼성전자`)이고 상위 조직은 청록 글자로 누르면 그 조직 화면, 현재 조직은 굵은 글자다.
/// 팔로우 줄(`팔로워 n명` · 팔로우 단추)은 이름 · 경로 줄 아래, 개수 줄 앞에 둔다. 조직 응답이 오기 전에는 가진 요약(이름 · 로고)만 그린다
struct OrganizationHeadView: View {
  let summary: OrganizationSummary
  /// 조직 응답이 와야 아는 상위 조직 사슬. 아직 없으면 경로 줄이 없다
  let ancestors: [OrganizationSummary]?
  let counts: [DearbyCountLine.Item]
  let follow: FollowStore
  @Binding var toast: ToastMessage?
  let openAncestor: (OrganizationSummary) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      banner
        .padding(.bottom, 38)
        .overlay(alignment: .bottomLeading) {
          OrganizationThumbnail(organization: summary, size: 76)
            .dearbyHeadThumbnailRing()
            .padding(.leading, 15)
        }
      Text(summary.name)
        .dearbyText(.title)
        .foregroundStyle(Color(.textPrimary))
        .padding(.top, 14)
        .accessibilityAddTraits(.isHeader)
      if let ancestors, !ancestors.isEmpty {
        pathLine(ancestors)
          .padding(.top, 6)
      }
      if follow.isLoaded {
        FollowRow(store: follow, toast: $toast)
          .padding(.top, 12)
      }
      if !counts.isEmpty {
        DearbyCountLine(items: counts)
          .padding(.top, 12)
      }
    }
  }

  /// 브랜드 색 면(색이 없으면 청록). 시안은 대각선으로 옅어지는 색이다
  private var banner: some View {
    let tint = HexColor(summary.brandColor)?.color ?? Color(.tealFill)
    return Color.clear
      .aspectRatio(345.0 / 170.0, contentMode: .fit)
      .background(
        LinearGradient(
          colors: [tint, tint.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
      )
      .clipShape(.rect(cornerRadius: DearbyRadius.card, style: .continuous))
      .accessibilityHidden(true)
  }

  private func pathLine(_ ancestors: [OrganizationSummary]) -> some View {
    WrappingHStack(spacing: 6) {
      Image(systemName: "building.2")
        .font(.footnote)
        .foregroundStyle(Color(.textSecondary))
        .accessibilityHidden(true)
      ForEach(ancestors) { ancestor in
        Button(ancestor.name) { openAncestor(ancestor) }
          .buttonStyle(.borderless)
          .dearbyText(.body)
          .foregroundStyle(Color.accentColor)
          .accessibilityHint("상위 조직 화면 열기")
        Image(systemName: "chevron.right")
          .font(.caption2.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
          .accessibilityHidden(true)
      }
      Text(summary.name)
        .font(.dearby(.body).weight(.semibold))
        .foregroundStyle(Color(.textPrimary))
        .accessibilityHidden(true)
    }
  }
}
