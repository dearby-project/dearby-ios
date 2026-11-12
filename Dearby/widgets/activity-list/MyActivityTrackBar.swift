import SwiftUI

/// 내 활동 행의 진행 트랙(시안 `trk`): 칸마다 막대(지난 칸 청록 채움, 지금 칸 청록 테두리, 남은 칸 회색)와 아래 단계 이름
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

  private static let barHeight: CGFloat = 5

  @ViewBuilder
  private func bar(_ state: MyActivityTrack.State) -> some View {
    switch state {
    case .past:
      Capsule().fill(Color.accentColor).frame(height: Self.barHeight)
    case .current:
      Capsule().fill(Color(.screenBackground))
        .overlay { Capsule().strokeBorder(Color.accentColor, lineWidth: 1.5) }
        .frame(height: Self.barHeight)
    case .upcoming:
      // 아직 오지 않은 칸을 나타내는 비활성 표시라 회색 면을 쓴다
      Capsule().fill(Color(.surface)).frame(height: Self.barHeight)
    }
  }
}
