import SwiftUI

/// 지난 활동 추가 검색 결과의 행: 활동 행 모양(`ActivityRowFrame`) 아래 글 열에 지금 상태와 동작을 놓는다.
/// 누르기 전은 `참여했어요`, 누른 뒤는 `참여했어요`(수료면 `수료`) 칩 + `본인이 기록함` + `취소`, 호스트가 연 활동은 `확인 기다리는 중` + `요청 취소`
/// (확인되면 `확인됐어요`, 거절되면 `거절됨`). 앱 안에서 신청한 기록이 따로 있으면 `신청한 활동`만 보인다
struct PastActivityResultRow: View {
  let activity: ActivitySummary
  let attendance: PastActivityAddModel.Attendance
  let isBusy: Bool
  let attend: () -> Void
  let withdraw: () -> Void

  var body: some View {
    ActivityRowFrame(program: activity.program, name: activity.name) {
      if let period = ActivityLabels.headPeriod(activity.period, today: .today()) {
        DearbyMetaLine(systemImage: "calendar", label: "기간", value: period)
      }
      actions.padding(.top, 4)
    }
  }

  @ViewBuilder
  private var actions: some View {
    switch attendance {
    case .available:
      Button("참여했어요", action: attend)
        .buttonStyle(.dearby(.outline, size: .small))
        .disabled(isBusy)
        .accessibilityHint("이 활동에 참여했다고 기록해요")
    case .attended(let completed):
      HStack(spacing: 6) {
        DearbyBadge("참여했어요", kind: .mint, systemImage: "checkmark")
        if completed { DearbyBadge("수료", kind: .mint) }
        Text("본인이 기록함")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
        Spacer(minLength: 0)
        cancelButton("취소")
      }
    case .awaiting:
      HStack(spacing: 6) {
        DearbyBadge("확인 기다리는 중", kind: .muted, systemImage: "hourglass")
        Spacer(minLength: 0)
        cancelButton("요청 취소")
      }
    case .confirmed(let completed):
      HStack(spacing: 6) {
        DearbyBadge("확인됐어요", kind: .mint, systemImage: "checkmark")
        if completed { DearbyBadge("수료", kind: .mint) }
      }
    case .rejected:
      DearbyBadge("거절됨", kind: .muted)
    case .applied:
      DearbyBadge("신청한 활동", kind: .muted)
    }
  }

  private func cancelButton(_ title: String) -> some View {
    Button(title, action: withdraw)
      .dearbyText(.controlLabel)
      .foregroundStyle(Color(.mintForeground))
      .frame(minWidth: 44, minHeight: 44)
      .buttonStyle(.borderless)
      .disabled(isBusy)
  }
}
