import SwiftUI

/// `LIVE` 알약 토글(계약 02 "앱의 Live 카드", 2026-11-23 사용자 결정 "그냥 Live 비활성화 상태랑 활성화 상태만"):
/// 내 활동 줄의 로고 아래와 홈 맨 위 Live 카드의 머리 줄에서 잠금 화면 띄우기를 켜고 끈다. `DearbyLivePill` 자체가 단추다.
/// 알약 크기는 그대로 두고 누르는 자리만 44pt 이상으로 넓힌다(부르는 쪽이 알약 자리에 얹는다).
///
/// * 꺼짐(비활성): 면 없이 선 + 보조 글자색인 알약. 누르면 30분 전 규칙과 상관없이 그 활동의 라이브 액티비티(다이나믹 아일랜드 포함)를 바로 띄우고(`pin`)
///   켜진 모양(청록으로 채운 알약)이 된다. 다시 누르면 내린다(`unpin`)
/// * 시스템 설정에서 라이브 액티비티가 꺼져 있으면 꺼진 모양으로 두고, 누르면 켜는 방법과 `설정 열기`를 알림창으로 알린다
/// * 화면 읽기: 이름 `잠금 화면에 띄우기` · `그만 띄우기`, 켜짐은 `isSelected`
struct TodayLiveToggle: View {
  let activityID: String
  @Environment(\.openURL) private var openURL
  @State private var isExplainingOff = false
  private let controller = TodayLiveActivityController.shared

  var body: some View {
    let isEnabled = controller.isEnabled
    let isShown = isEnabled && controller.shownIDs.contains(activityID)
    Button {
      guard isEnabled else {
        isExplainingOff = true
        return
      }
      Task {
        if isShown {
          await controller.unpin(activityID)
        } else {
          await controller.pin(activityID)
        }
      }
    } label: {
      DearbyLivePill(isOn: isShown)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(.rect)
    }
    .buttonStyle(.dearbyPress(cornerRadius: DearbyRadius.control))
    .accessibilityLabel(isShown ? "그만 띄우기" : "잠금 화면에 띄우기")
    .accessibilityAddTraits(isShown ? .isSelected : [])
    .accessibilityHint(isEnabled ? "" : "라이브 액티비티가 꺼져 있어요. 누르면 켜는 방법을 알려 줘요")
    .alert("라이브 액티비티가 꺼져 있어요", isPresented: $isExplainingOff) {
      Button("설정 열기") {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
      }
      Button("닫기", role: .cancel) {}
    } message: {
      Text("설정의 Dearby에서 라이브 액티비티를 켜면 오늘 일정을 잠금 화면과 다이나믹 아일랜드에 띄울 수 있어요.")
    }
  }
}

extension View {
  /// `ActivityRowShell.liveSlot`이나 Live 카드의 알약 자리(`RowLiveSlotKey`)에 `LIVE` 토글을 얹는다. 링크 밖에서 따로 눌린다
  func todayLiveToggleOverlay(activityID: String, isOn: Bool = true) -> some View {
    overlayPreferenceValue(RowLiveSlotKey.self) { anchor in
      if isOn, let anchor {
        GeometryReader { proxy in
          let slot = proxy[anchor]
          TodayLiveToggle(activityID: activityID)
            .frame(width: max(slot.width, 44), height: max(slot.height, 44))
            .position(x: slot.midX, y: slot.midY)
        }
      }
    }
  }
}
