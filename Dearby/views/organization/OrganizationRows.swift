import SwiftUI

/// 조직 화면의 프로그램 행(시안 ⑦): 왼쪽 열은 종류 라벨 → 64 썸네일, 글 열은 조직 줄(오른쪽에 모집 중이 있으면 `모집 중 n` 캡슐) →
/// 프로그램 이름 → `최근 활동 2026년 10월`. 누르는 동작은 부르는 쪽이 `NavigationLink`로 감싼다
struct OrganizationProgramRow: View {
  let program: Program
  let today: CalendarDay

  var body: some View {
    HStack(alignment: .top, spacing: 12) {
      VStack(spacing: 6) {
        ProgramKindLabel(kind: program.kind)
        ProgramThumbnail(program: program, size: 64)
      }
      .frame(width: 64)
      VStack(alignment: .leading, spacing: 3) {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          if let hostName = program.hostName {
            Text(hostName)
              .font(.dearby(.caption))
              .foregroundStyle(Color(.textSecondary))
              .lineLimit(1)
          }
          Spacer(minLength: 0)
          if let open = program.activityCounts?.open, open > 0 {
            Text("모집 중 \(open)")
              .font(.dearby(.badge))
              .foregroundStyle(Color.accentColor)
              .padding(.horizontal, 10)
              .padding(.vertical, 4)
              .background(Color(.tealSoft), in: .capsule)
              .fixedSize()
          }
        }
        Text(program.name)
          .font(.dearby(.headline))
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
          .padding(.bottom, 2)
        if let latest = ProgramLabels.latestActivity(program, today: today) {
          DearbyMetaLine(systemImage: "calendar", label: latest.label, value: latest.value)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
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
        .font(.dearby(.headline))
        .foregroundStyle(Color(.textPrimary))
        .lineLimit(2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(organization.name)
  }
}
