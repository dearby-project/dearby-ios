import SwiftUI

/// 행의 종류 라벨: 아이콘과 이름을 작게(웹 KindLabel, 12/600 보조색). 모르는 종류면 그리지 않는다.
/// 접근성 글자 크기에서는 왼쪽 열(64)에 들어가지 않아 글 열 위 메타 줄에 놓이므로(`ActivityRowShell`) 말줄임 없이 다 보인다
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
  @Environment(\.dynamicTypeSize) private var typeSize

  func makeBody(configuration: Configuration) -> some View {
    let large = typeSize.isAccessibilitySize
    HStack(alignment: .firstTextBaseline, spacing: 3) {
      configuration.icon.font(.caption2)
      configuration.title.font(.dearby(.microSemibold))
        .lineLimit(large ? nil : 1)
        .minimumScaleFactor(large ? 1 : 0.8)
        .fixedSize(horizontal: false, vertical: true)
    }
    .foregroundStyle(Color(.textSecondary))
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
