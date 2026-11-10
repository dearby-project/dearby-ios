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

  var body: some View {
    HStack(spacing: 14) {
      ForEach(items) { item in
        HStack(spacing: 3) {
          Text(item.count, format: .number)
            .font(.dearby(.controlLabel))
            .foregroundStyle(Color(.textPrimary))
          Text(item.label)
        }
      }
    }
    .font(.dearby(.caption))
    .foregroundStyle(Color(.textSecondary))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(items.map { "\($0.label) \($0.count)개" }.joined(separator: ", "))
  }
}
