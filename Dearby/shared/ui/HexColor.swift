import SwiftUI

/// 서버가 주는 `#RRGGBB` 색(브랜드 색). 형식이 맞을 때만 만든다
nonisolated struct HexColor: Hashable, Sendable {
  let red: Double
  let green: Double
  let blue: Double

  init?(_ text: String?) {
    guard let text, text.utf8.count == 7, text.hasPrefix("#"),
      text.dropFirst().allSatisfy(\.isHexDigit),
      let value = UInt32(text.dropFirst(), radix: 16)
    else { return nil }
    red = Double((value >> 16) & 0xFF) / 255
    green = Double((value >> 8) & 0xFF) / 255
    blue = Double(value & 0xFF) / 255
  }

  /// 밝은 바탕이라 어두운 글자가 더 잘 읽히는 색인가(WCAG 상대 휘도, 흰 글자와 검은 글자의 대비가 같아지는 0.179 기준)
  var isLight: Bool {
    func linear(_ value: Double) -> Double {
      value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue) > 0.179
  }

  var color: Color {
    Color(red: red, green: green, blue: blue)
  }
}
