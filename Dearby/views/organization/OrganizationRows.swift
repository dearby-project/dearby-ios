import SwiftUI

/// 조직 화면의 프로그램 행(시안 ⑦): 왼쪽 열은 종류 라벨 → 64 썸네일, 글 열은 조직 줄(오른쪽에 모집 중이 있으면 `모집 중 n` 캡슐) →
/// 프로그램 이름 → `최근 활동 2026년 10월`. 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다
struct OrganizationProgramRow: View {
  let program: Program
  let today: CalendarDay
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let large = typeSize.isAccessibilitySize
    // 썸네일의 세로 가운데를 글 열의 세로 가운데에 맞춘다(활동 행과 같다). 접근성 글자 크기에서는 종류 라벨이 왼쪽 열(64)에
    // 들어가지 않아 글 열 맨 위로 올리고 썸네일은 위에 맞춘다(`ActivityRowShell`과 같다)
    HStack(alignment: large ? .top : .dearbyRowThumbnail, spacing: 12) {
      VStack(spacing: 6) {
        if !large { ProgramKindLabel(kind: program.kind) }
        ProgramThumbnail(program: program, size: 64)
          .alignmentGuide(.dearbyRowThumbnail) { $0[VerticalAlignment.center] }
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 3) {
        if large {
          ProgramKindLabel(kind: program.kind).padding(.bottom, 2)
        }
        // 큰 글씨에서는 `모집 중 n` 캡슐을 조직 이름 옆에 두지 않고 아래 줄로 내린다
        let hostLine = HStack(alignment: .firstTextBaseline, spacing: 8) {
          if let hostName = program.hostName {
            Text(hostName)
              .dearbyText(.caption)
              .foregroundStyle(Color(.textSecondary))
              .lineLimit(large ? 3 : 1)
          }
          if !large { Spacer(minLength: 0) }
          if !large, let open = program.activityCounts?.open, open > 0 {
            DearbyBadge("모집 중 \(open)", kind: .mint)
          }
        }
        hostLine
        Text(program.name)
          .dearbyText(.headline)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(large ? nil : 2)
          .padding(.bottom, 2)
        if large, let open = program.activityCounts?.open, open > 0 {
          DearbyBadge("모집 중 \(open)", kind: .mint)
        }
        if let latest = ProgramLabels.latestActivity(program, today: today) {
          DearbyMetaLine(systemImage: "calendar", label: latest.label, value: latest.value)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .dearbyCompactRow()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(ProgramLabels.programRowSpoken(program, today: today))
  }
}

/// 하위 조직 행: 로고 또는 첫 글자 썸네일 + 이름
struct ChildOrganizationRow: View {
  let organization: OrganizationSummary

  var body: some View {
    HStack(spacing: 12) {
      OrganizationThumbnail(organization: organization, size: 64)
      Text(organization.name)
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .lineLimit(2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .dearbyCompactRow()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(organization.name)
  }
}
