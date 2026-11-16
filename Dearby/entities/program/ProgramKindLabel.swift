import SwiftUI

/// 행의 종류 라벨: 아이콘과 이름을 작게(웹 KindLabel, 11/600 보조색). 모르는 종류면 그리지 않는다
struct ProgramKindLabel: View {
  let kind: String

  var body: some View {
    if let name = ProgramKind.label(for: kind) {
      Label(name, systemImage: ProgramKind.symbol(for: kind))
        .labelStyle(KindLabelStyle())
    }
  }
}

private struct KindLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 3) {
      configuration.icon.font(.caption2)
      configuration.title.font(.dearby(.microSemibold)).lineLimit(1).minimumScaleFactor(0.8)
    }
    .foregroundStyle(Color(.textSecondary))
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
