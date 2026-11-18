import SwiftUI

/// 화면 머리의 개수 줄(시안 `cnts`): 굵은 숫자 + 라벨을 13pt로 나란히(`1 모집 중 · 0 모집 예정 · 0 지난 활동`).
/// 화면 읽기에는 한 덩어리로 `모집 중 1개, 모집 예정 0개, …`로 읽는다
struct DearbyCountLine: View {
  struct Item: Identifiable {
    let count: Int
    let label: String
    var id: String { label }
  }

  let items: [Item]

  /// 항목끼리는 폭이 모자라면 다음 줄로 넘어가고(`WrappingHStack`), 항목 안은 한 글이라 낱말 단위로만 줄바꿈한다
  /// (칸을 숫자 · 라벨로 나누면 큰 글씨에서 라벨이 글자 중간에서 꺾인다)
  var body: some View {
    WrappingHStack(spacing: 10) {
      ForEach(items) { item in
        let count = Text(item.count, format: .number)
          .font(.dearby(.controlLabel)).foregroundStyle(Color(.textPrimary))
        Text("\(count) \(item.label)")
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .dearbyText(.caption)
    .foregroundStyle(Color(.textSecondary))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(items.map { "\($0.label) \($0.count)개" }.joined(separator: ", "))
  }
}
