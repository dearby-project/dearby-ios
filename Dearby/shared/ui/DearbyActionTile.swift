import SwiftUI

/// 행동 줄의 칸 하나(활동 상세의 담기 · 열리면 알림): 위에 22pt 기호, 아래에 13/600 글, 조작 면(`dearbyControlSurface`). 켜진 상태는 민트 면에 민트 위 청록 글자다.
/// 누르는 동작은 부르는 쪽이 `Button` · `Menu`의 라벨로 감싼다. 한 줄에 여러 칸을 나란히 두면 폭을 똑같이 나누고 높이를 가장 큰 칸에 맞춘다.
/// 큰 글씨에서는 글이 칸 안에서 줄바꿈한다(잘리지 않는다)
struct DearbyActionTile: View {
  let title: String
  let systemImage: String
  /// 켜진 상태(담겼다 · 알림을 걸었다)
  var isOn = false

  var body: some View {
    VStack(spacing: 5) {
      Image(systemName: systemImage)
        .font(.system(size: 22))
        .foregroundStyle(isOn ? Color(.mintForeground) : Color.accentColor)
        .accessibilityHidden(true)
      Text(title)
        .dearbyText(.controlLabel)
        .foregroundStyle(isOn ? Color(.mintForeground) : Color(.textPrimary))
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(.horizontal, 8)
    .padding(.vertical, 8)
    .frame(maxWidth: .infinity, minHeight: 66, maxHeight: .infinity)
    .dearbyControlSurface(
      cornerRadius: DearbyRadius.section, fill: isOn ? Color(.mintSolid) : Color(.control)
    )
    .contentShape(.rect)
  }
}

#Preview {
  HStack(spacing: 10) {
    DearbyActionTile(title: "내 활동에 추가", systemImage: "plus.circle")
    DearbyActionTile(title: "알림 받는 중", systemImage: "bell.fill", isOn: true)
  }
  .fixedSize(horizontal: false, vertical: true)
  .padding(DearbyMetrics.screenHorizontal)
  .background(Color(.screenBackground))
}
