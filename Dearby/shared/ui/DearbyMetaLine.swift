import SwiftUI

/// 목록 행과 상세 머리의 메타 줄(시안 `meta`): 아이콘 · 굵은 라벨 · 값. 값이 길면 라벨 옆 자리에서 줄바꿈한다.
/// 아이콘은 장식이라 화면 읽기에서 숨기고, 라벨과 값은 한 덩어리로 읽는다
struct DearbyMetaLine: View {
  let systemImage: String
  var label: String?
  let value: String

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 6) {
      Image(systemName: systemImage)
        .font(.footnote)
        .foregroundStyle(Color(.textSecondary))
        .frame(width: 14)
        .accessibilityHidden(true)
      if let label {
        Text(label)
          .font(.dearby(.controlLabel))
          .foregroundStyle(Color(.textPrimary))
      }
      Text(value)
        .font(.dearby(.caption))
        .foregroundStyle(Color(.textSecondary))
        .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }
}
