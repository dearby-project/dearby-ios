import SwiftUI

/// 내 활동 행의 진행 트랙(시안 `trk`): 칸마다 막대(지난 칸 청록 채움, 지금 칸 청록 테두리, 남은 칸 민트)와 아래 단계 이름
/// (지금 칸은 굵게), 4칸을 넘으면 막대 줄 끝에 `+N`. 칸 하나가 막대와 이름을 함께 가져 둘이 늘 같은 폭이다
struct MyActivityTrackBar: View {
  let track: MyActivityTrack.Track

  var body: some View {
    HStack(alignment: .top, spacing: 4) {
      ForEach(track.stages) { stage in
        VStack(alignment: .leading, spacing: 4) {
          bar(stage.state)
          Text(stage.title)
            .font(.dearby(stage.state == .current ? .microBold : .micro))
            .foregroundStyle(Color(stage.state == .current ? .textPrimary : .textSecondary))
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      if track.hiddenAfter > 0 {
        Text("+\(track.hiddenAfter)")
          .font(.dearby(.microBold))
          .foregroundStyle(Color(.textSecondary))
          .frame(height: Self.barHeight)
      }
    }
    .accessibilityHidden(true)
  }

  private static let barHeight: CGFloat = 6

  /// 막대(웹 ProgressTrack): 높이 6, 모서리 3. 지난 칸과 지금 칸의 테두리는 두 모드 모두 청록 채움색(`TealFill`)이고
  /// 남은 칸은 민트다(회색 면을 쓰지 않는다)
  @ViewBuilder
  private func bar(_ state: MyActivityTrack.State) -> some View {
    let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
    switch state {
    case .past:
      shape.fill(Color(.tealFill)).frame(height: Self.barHeight)
    case .current:
      shape.fill(Color(.screenBackground))
        .overlay { shape.strokeBorder(Color(.tealFill), lineWidth: 1.5) }
        .frame(height: Self.barHeight)
    case .upcoming:
      shape.fill(Color(.tealSoft)).frame(height: Self.barHeight)
    }
  }
}
