import SwiftUI

/// 대기열 카드의 프로그램 화면(시안 ㉒-F의 오른쪽 칸, 폰은 카드를 눌러 시트로 연다): 배너 → 이름 → 조직 줄 → 종류 → 분야 칩 → 개수 줄 → 모집 중 활동.
/// 대기열은 예시 데이터라 서버를 부르지 않고 `QueueProgram`만으로 그린다. 모집 중 행은 서버에 없는 활동이라 누를 수 없다(표시만)
struct QueueProgramSheet: View {
  let program: QueueProgram

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        QueueCoverTile(program: program, logoSize: 56)
          .frame(height: 170)
          .clipShape(RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous))
          .padding(.bottom, 4)
        Text(program.title)
          .font(.dearby(.title))
          .foregroundStyle(Color(.textPrimary))
        Text(program.organization)
          .font(.dearby(.body))
          .foregroundStyle(Color(.textSecondary))
        if let kind = ProgramKind.label(for: program.kind) {
          Label(kind, systemImage: ProgramKind.symbol(for: program.kind))
            .font(.dearby(.caption))
            .foregroundStyle(Color(.textSecondary))
        }
        if !program.fields.isEmpty {
          DearbyTagChips(names: program.fields)
        }
        DearbyCountLine(items: [
          .init(count: program.counts[0], label: "모집 중"),
          .init(count: program.counts[1], label: "모집 예정"),
          .init(count: program.counts[2], label: "지난 활동"),
        ])
        if !program.desc.isEmpty {
          Text(program.desc)
            .font(.dearby(.body))
            .foregroundStyle(Color(.textPrimary))
        }
        if !program.openActivities.isEmpty {
          Text("모집 중")
            .font(.dearby(.section))
            .foregroundStyle(Color(.textPrimary))
            .accessibilityAddTraits(.isHeader)
            .padding(.top, 16)
          ForEach(program.openActivities) { activity in
            row(activity)
          }
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.vertical, 24)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(Color(.screenBackground))
  }

  private func row(_ activity: QueueProgram.OpenActivity) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(activity.hostLine)
        .font(.dearby(.caption))
        .foregroundStyle(Color(.textSecondary))
      Text(activity.title)
        .font(.dearby(.headline))
        .foregroundStyle(Color(.textPrimary))
      DearbyMetaLine(systemImage: "calendar", value: activity.recruitment)
      if let place = activity.place {
        DearbyMetaLine(systemImage: "mappin", label: "장소", value: place)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}
