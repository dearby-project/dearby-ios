import Lottie
import SwiftUI

/// Live 방송 아이콘(가운데 점 + 양쪽 호 둘씩). 직접 만든 Lottie `shared/assets/lottie/live.json`을 그린다
/// (원본은 디자인 시스템 `static/lottie/live.json`, 같은 내용을 Android도 쓴다. 24 격자 · 선 1.8 · 둥근 끝, 60fps 84프레임 = 1.4초 고리).
///
/// * 꺼짐: 0프레임(정지 아이콘)에 세우고 보조 글자색(`TextSecondary`)
/// * 켜짐: 강조색(`AccentColor`, 청록 글자색)으로 0프레임부터 고리로 돈다. 첫 프레임과 끝 프레임이 정지 아이콘이라 이음매가 없다
/// * 켜짐 → 꺼짐: 남은 고리를 두 배 빠르게 끝까지 돌려 정지 아이콘에서 멈춘다(짧은 전환)
/// * 동작 줄이기(Reduce Motion): 움직이지 않고 0프레임에 세운 채 색만 바꾼다
///
/// 색은 Lottie 자료에 검정으로 두고 keypath `**.Color`(점의 `Fill 1` · 호의 `Stroke 1`)에 런타임에 입힌다. 화면 읽기에서는 숨긴다(이름은 단추가 준다)
struct DearbyLiveIcon: View {
  let isOn: Bool
  var size: CGFloat = 24

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.self) private var environment
  /// 꺼진 뒤 남은 고리를 마저 도는 중
  @State private var isSettling = false

  private static let animation = LottieAnimation.named("live")

  var body: some View {
    let color = (isOn ? Color.accentColor : Color(.textSecondary)).resolve(in: environment)
    LottieView(animation: Self.animation)
      .playbackMode(playback)
      .animationSpeed(isSettling ? 2 : 1)
      // 고리를 끊고 넘어갈 때도 불린다(completed false). 끝까지 돈 때만 멈춘 모양으로 돌린다
      .animationDidFinish { completed in if completed { isSettling = false } }
      .valueProvider(
        ColorValueProvider(
          LottieColor(
            r: Double(color.red), g: Double(color.green), b: Double(color.blue),
            a: Double(color.opacity))),
        for: AnimationKeypath(keypath: "**.Color")
      )
      .resizable()
      .frame(width: size, height: size)
      .onChange(of: isOn) { _, on in isSettling = !on && !reduceMotion }
      .accessibilityHidden(true)
  }

  private var playback: LottiePlaybackMode {
    if reduceMotion { return .paused(at: .frame(0)) }
    if isOn { return .playing(.fromProgress(0, toProgress: 1, loopMode: .loop)) }
    if isSettling { return .playing(.fromProgress(nil, toProgress: 1, loopMode: .playOnce)) }
    return .paused(at: .frame(0))
  }
}
