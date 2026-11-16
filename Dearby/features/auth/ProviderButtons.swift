import SwiftUI

/// 로그인 버튼의 보이는 높이. 셋 모두 같은 높이의 캡슐이다.
/// Apple 지침(HIG "Sign in with Apple")은 제목 크기를 버튼 높이의 43%로 정해서, 높이 40에 17pt 글자가 그 비율에 맞는다
let signInButtonHeight: CGFloat = 40
/// 버튼 한 칸의 높이(누르는 자리). 보이는 면은 이 안에서 가운데에 놓인다
let signInButtonSlotHeight: CGFloat = 44

/// Apple 로그인 버튼. 시스템 `SignInWithAppleButton` 대신 다른 두 버튼과 같은 부품으로 직접 그린다(사용자 결정 2026-11-16):
/// 시스템 버튼은 글꼴(SF)과 굵기, 로고 크기를 바꿀 수 없어 Apple만 다르게 보였다. 로고는 SF Symbol `apple.logo`, 문구는 `Apple로 계속하기`,
/// 라이트는 검정 면에 흰 로고 · 글자, 다크는 흰 면에 검정 로고 · 글자다(로고와 글자는 늘 같은 색. 색이 화면 모드를 따라 바로 바뀐다).
/// Apple 지침(HIG "Sign in with Apple")의 공식 로고 자산 조건과 43% 글자 크기 규칙을 그대로 따르지 않은 맞춤 버튼이라
/// 심사에서 지적되면 시스템 버튼으로 되돌린다(README "로그인")
struct AppleSignInButton: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 8) {
        // 로고 글리프는 글자보다 위로 솟아 보여 1pt 내린 듯 보이게 위쪽으로 당긴다(글자의 가운데에 맞춘다)
        Image(systemName: "apple.logo")
          .font(.system(size: 19, weight: .medium))
          .offset(y: -1)
          .accessibilityHidden(true)
        Text("Apple로 계속하기")
      }
    }
    .buttonStyle(
      SignInButtonStyle(
        background: Color(light: 0x000000, dark: 0xFFFFFF),
        foreground: Color(light: 0xFFFFFF, dark: 0x000000))
    )
    .accessibilityLabel("Apple로 계속하기")
  }
}

/// Google 로그인 버튼(Google 브랜드 지침): 공식 "G"(asset `GoogleG`, 출처는 README "로그인")와 행동 문구.
/// 테두리 없는 지침의 중립 버튼(#F2F2F2 바탕 · #1F1F1F 글자)을 라이트 · 다크 모두 쓴다(다크의 흰 Apple 버튼과 맞춘다).
struct GoogleSignInButton: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        Image(.googleG).resizable().frame(width: 20, height: 20)
          .accessibilityHidden(true)
        Text("Google 계정으로 계속하기")
      }
    }
    .buttonStyle(
      SignInButtonStyle(
        background: Color(light: 0xF2F2F2, dark: 0xF2F2F2),
        foreground: Color(light: 0x1F1F1F, dark: 0x1F1F1F)))
  }
}

/// 디스코드 로그인 버튼: 블러플(#5865F2) 바탕에 흰 공식 심볼(asset `DiscordSymbol`)과 행동 문구(디자인 시스템 "서비스 로고" 디스코드)
struct DiscordSignInButton: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        Image(.discordSymbol).resizable().scaledToFit().frame(width: 22, height: 17)
          .accessibilityHidden(true)
        Text("Discord로 계속하기")
      }
    }
    .buttonStyle(
      SignInButtonStyle(
        background: Color(light: 0x5865F2, dark: 0x5865F2), foreground: .white))
  }
}

/// 브랜드 색 캡슐 버튼. 눌린 동안 흐리게 한다(바탕을 직접 칠해 시스템 버튼 강조를 쓸 수 없어서)
private struct SignInButtonStyle: ButtonStyle {
  let background: Color
  let foreground: Color
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .dearbyText(.headline)
      .foregroundStyle(foreground)
      .frame(maxWidth: .infinity, minHeight: signInButtonHeight)
      .background(background, in: .capsule)
      // 보이는 면은 40이고 누르는 자리는 위아래로 44까지 넓힌다
      .frame(minHeight: signInButtonSlotHeight)
      .contentShape(.rect)
      .opacity(configuration.isPressed || !isEnabled ? 0.6 : 1)
  }
}

extension Color {
  /// 브랜드 지침이 정한 고정 색(라이트 · 다크). 앱 색 역할(Assets)이 아니라서 여기서만 쓴다.
  /// UIKit이 색을 아무 스레드에서나 물을 수 있어 MainActor에 묶지 않는다
  nonisolated fileprivate init(light: UInt32, dark: UInt32) {
    self.init(
      uiColor: UIColor { traits in
        let hex = traits.userInterfaceStyle == .dark ? dark : light
        return UIColor(
          red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
          blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
      })
  }
}

#Preview {
  VStack(spacing: 8) {
    AppleSignInButton {}
    GoogleSignInButton {}
    DiscordSignInButton {}
  }
  .padding()
}
