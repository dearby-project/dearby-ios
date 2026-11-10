import SwiftUI

/// 로그인 버튼 높이. Apple 버튼과 같은 줄 맞춤으로 셋 모두 같은 높이의 캡슐이다
let signInButtonHeight: CGFloat = 50

/// Google 로그인 버튼(Google 브랜드 지침): 공식 "G"(asset `GoogleG`, 출처는 README "로그인")와 행동 문구.
/// 바탕은 지침의 라이트 #FFFFFF · 다크 #131314만 쓴다(잘라 낸 G 그림의 모서리에 그 바탕색이 들어 있다).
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
        background: Color(light: 0xFFFFFF, dark: 0x131314),
        foreground: Color(light: 0x1F1F1F, dark: 0xE3E3E3),
        border: Color(light: 0x747775, dark: 0x8E918F)))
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
        background: Color(light: 0x5865F2, dark: 0x5865F2), foreground: .white, border: nil))
  }
}

/// 브랜드 색 캡슐 버튼. 눌린 동안 흐리게 한다(바탕을 직접 칠해 시스템 버튼 강조를 쓸 수 없어서)
private struct SignInButtonStyle: ButtonStyle {
  let background: Color
  let foreground: Color
  let border: Color?
  @Environment(\.isEnabled) private var isEnabled

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 17, weight: .semibold))
      .foregroundStyle(foreground)
      .frame(maxWidth: .infinity, minHeight: signInButtonHeight)
      .background(background, in: .capsule)
      .overlay {
        if let border { Capsule().strokeBorder(border, lineWidth: 1) }
      }
      .contentShape(.capsule)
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
  VStack(spacing: 12) {
    GoogleSignInButton {}
    DiscordSignInButton {}
  }
  .padding()
}
