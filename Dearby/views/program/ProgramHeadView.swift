import SwiftUI

/// 프로그램 화면의 머리(시안 ⑤⑥): 배너(커버, 없으면 브랜드 색) → 배너에 걸친 로고 → 이름 → 조직 줄(상위 조직이 있으면 메뉴) →
/// 종류 줄 → 팔로우 줄(`팔로워 n명` · 팔로우 단추) → 태그 칩 → 개수 줄.
/// 프로그램 응답이 오기 전에는 활동 응답에 실려 온 프로그램으로 먼저 그린다
struct ProgramHeadView: View {
  let program: Program
  let follow: FollowStore
  @Binding var toast: ToastMessage?
  let openOrganization: (OrganizationSummary) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ProgramCover(program: program, fixedRatio: 345.0 / 170.0)
        .padding(.bottom, Self.avatarOverlap)
        .overlay(alignment: .bottomLeading) {
          ProgramThumbnail(program: program, size: 76)
            .dearbyHeadThumbnailRing()
            .padding(.leading, 15)
        }
      Text(program.name)
        .dearbyText(.title)
        .foregroundStyle(Color(.textPrimary))
        .padding(.top, 14)
        .accessibilityAddTraits(.isHeader)
      organizationLine
        .padding(.top, 6)
      if let kind = ProgramKind.label(for: program.kind) {
        Label(kind, systemImage: ProgramKind.symbol(for: program.kind))
          .labelStyle(.dearbyInline)
          .dearbyText(.body)
          .foregroundStyle(Color(.textSecondary))
          .padding(.top, 6)
      }
      if follow.isLoaded {
        FollowRow(store: follow, toast: $toast)
          .padding(.top, 12)
      }
      if !program.tags.isEmpty {
        DearbyTagChips(names: program.tags.map(\.name))
          .padding(.top, 12)
      }
      let counts = ProgramLabels.programCounts(program.activityCounts)
      if !counts.isEmpty {
        DearbyCountLine(items: counts)
          .padding(.top, 12)
      }
    }
  }

  /// 아바타가 배너 아래로 내려오는 높이(절반 남짓)
  private static let avatarOverlap: CGFloat = 38

  /// 조직 줄: 상위 조직이 없으면 바로 조직 화면으로, 있으면 이 조직부터 위로의 사슬을 메뉴로 보인다(시안 ⑤⑥)
  @ViewBuilder
  private var organizationLine: some View {
    if let organization = program.organization {
      organizationButton(organization)
    } else if let hostName = program.hostName {
      // 사용자가 연 프로그램: 열 조직 화면이 없어 이름만 보인다
      organizationLabel(hostName, chevron: nil)
        .accessibilityElement(children: .combine)
    }
  }

  @ViewBuilder
  private func organizationButton(_ organization: Organization) -> some View {
    if organization.ancestors.isEmpty {
      Button {
        openOrganization(organization.summary)
      } label: {
        organizationLabel(organization.name, chevron: "chevron.right")
      }
      .buttonStyle(.borderless)
      .accessibilityLabel(organization.name)
      .accessibilityHint("조직 화면 열기")
    } else {
      Menu {
        ForEach(Array(organization.menuChain.enumerated()), id: \.element.id) { index, item in
          Button {
            openOrganization(item)
          } label: {
            Text(item.name)
            Text(index == 0 ? "조직" : "상위 조직")
          }
        }
      } label: {
        organizationLabel(organization.name, chevron: "chevron.down")
      }
      .buttonStyle(.borderless)
      .accessibilityLabel(organization.name)
      .accessibilityHint("상위 조직 보기")
    }
  }

  private func organizationLabel(_ name: String, chevron: String?) -> some View {
    HStack(spacing: 8) {
      Image(systemName: "building.2")
        .font(.footnote)
        .foregroundStyle(Color(.textSecondary))
        .accessibilityHidden(true)
      Text(name)
        .dearbyText(.body)
        .foregroundStyle(Color(.textPrimary))
      if let chevron {
        Image(systemName: chevron)
          .font(.caption2.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
      }
    }
    .contentShape(.rect)
  }
}
