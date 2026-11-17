import SwiftUI

/// 내 등록 요청 한 줄(지난 활동 추가의 "내가 요청한 활동"): 이름 → 조직 · 종류 · 기간 → 상태.
/// 상태는 `확인 중`(운영자가 보기 전) · `이어졌어요`(그 활동 이름) · `반려됐어요`(사유가 있으면 한 줄 아래)다.
/// 이어지기 전 요청(개인 기록)은 누르면 고치는 시트가 열리고 이어진 요청은 누를 수 없다(부르는 쪽이 `Button`으로 감싼다)
struct PastActivityRequestRow: View {
  let request: PastActivityRequest

  var body: some View {
    let record = request.record
    VStack(alignment: .leading, spacing: 3) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(record.name)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(2)
          .frame(maxWidth: .infinity, alignment: .leading)
        badge
      }
      if let caption = PersonalRecordLabels.caption(record) {
        Text(caption)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(2)
      }
      if request.status == .linked, let activity = request.activity {
        Text("‘\(activity.title)’에 이어졌어요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(2)
      }
      if request.status == .rejected, let reason = ActivityLabels.nonEmpty(record.reason) {
        Text(reason)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(3)
      }
    }
    .frame(minHeight: 44)
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private var badge: some View {
    switch request.status {
    case .pending: DearbyBadge("확인 중", kind: .muted, systemImage: "hourglass")
    case .linked: DearbyBadge("이어졌어요", kind: .mint, systemImage: "link")
    case .rejected: DearbyBadge("반려됨", kind: .muted)
    case .unknown: EmptyView()
    }
  }
}
