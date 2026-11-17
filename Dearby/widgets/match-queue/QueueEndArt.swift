import SwiftUI

/// 맞춤 대기열 끝 화면의 그림(시안 ㉒-b `qart`, 280×280): 겹친 명함 두 장, 청록 확인 배지, 반짝이 둘과 점 둘, 바닥 번짐.
/// 좌표는 시안 SVG의 것을 그대로 옮겼고 `size`에 맞춰 줄인다. 장식이라 화면 읽기에서는 숨긴다
struct QueueEndArt: View {
  var size: CGFloat = 280

  private static let shadow = Color(red: 0x0E / 255, green: 0x5F / 255, blue: 0x60 / 255)

  private var gloss: RadialGradient {
    RadialGradient(
      colors: [.white.opacity(0.75), .white.opacity(0)], center: UnitPoint(x: 0.4, y: 0.22),
      startRadius: 0, endRadius: 80)
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      Ellipse()
        .fill(Color(red: 0x0E / 255, green: 0x7F / 255, blue: 0x80 / 255).opacity(0.16))
        .frame(width: 184, height: 30)
        .blur(radius: 9)
        .offset(x: 48, y: 231)
      card(
        x: 52, y: 92, width: 152, height: 118, radius: 24, angle: -9, pivot: (128, 150),
        colors: [Color(hex: 0xCFEDEB), Color(hex: 0x9FD6D3)])
      front
      badge
      sparkles
    }
    .frame(width: 280, height: 280, alignment: .topLeading)
    .scaleEffect(size / 280, anchor: .topLeading)
    .frame(width: size, height: size, alignment: .topLeading)
    .accessibilityHidden(true)
  }

  private func card(
    x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, radius: CGFloat, angle: Double,
    pivot: (CGFloat, CGFloat), colors: [Color]
  ) -> some View {
    ZStack {
      RoundedRectangle(cornerRadius: radius, style: .continuous)
        .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
      RoundedRectangle(cornerRadius: radius, style: .continuous).fill(gloss)
    }
    .frame(width: width, height: height)
    .rotationEffect(
      .degrees(angle), anchor: UnitPoint(x: (pivot.0 - x) / width, y: (pivot.1 - y) / height)
    )
    .shadow(color: Self.shadow.opacity(0.18), radius: 8, y: 10)
    .offset(x: x, y: y)
  }

  /// 앞 명함: 흰색 → 옅은 청록 면과 사진 자리, 글줄 셋
  private var front: some View {
    ZStack(alignment: .topLeading) {
      ZStack {
        RoundedRectangle(cornerRadius: 26, style: .continuous)
          .fill(
            LinearGradient(
              colors: [.white, Color(hex: 0xD9F0EE)], startPoint: .top, endPoint: .bottom))
        RoundedRectangle(cornerRadius: 26, style: .continuous).fill(gloss)
        bar(x: 22, y: 26, width: 38, height: 38, radius: 12, hex: 0xCFEDEB, in: (58, 98))
        bar(x: 70, y: 30, width: 70, height: 12, radius: 6, hex: 0xBFE5E2, in: (58, 98))
        bar(x: 70, y: 50, width: 48, height: 10, radius: 5, hex: 0xD9F0EE, in: (58, 98))
        bar(x: 22, y: 80, width: 118, height: 10, radius: 5, hex: 0xD9F0EE, in: (58, 98))
      }
      .frame(width: 164, height: 122)
    }
    .frame(width: 164, height: 122)
    .rotationEffect(.degrees(5), anchor: UnitPoint(x: (140 - 58) / 164, y: (158 - 98) / 122))
    .shadow(color: Self.shadow.opacity(0.18), radius: 8, y: 10)
    .offset(x: 58, y: 98)
  }

  private func bar(
    x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, radius: CGFloat, hex: UInt32,
    in origin: (CGFloat, CGFloat)
  ) -> some View {
    RoundedRectangle(cornerRadius: radius, style: .continuous)
      .fill(Color(hex: hex))
      .frame(width: width, height: height)
      .frame(width: 164, height: 122, alignment: .topLeading)
      .offset(x: x, y: y)
  }

  private var badge: some View {
    ZStack {
      Circle().fill(.white).frame(width: 96, height: 96)
      Circle()
        .fill(
          RadialGradient(
            colors: [Color(hex: 0x6FD3CF), Color(hex: 0x1FA3A1), Color(hex: 0x006667)],
            center: UnitPoint(x: 0.36, y: 0.28), startRadius: 0, endRadius: 67)
        )
        .frame(width: 84, height: 84)
      Circle().fill(gloss).frame(width: 84, height: 84)
      Path { path in
        path.move(to: CGPoint(x: 28, y: 49))
        path.addLine(to: CGPoint(x: 42, y: 62))
        path.addLine(to: CGPoint(x: 69, y: 34))
      }
      .stroke(.white, style: StrokeStyle(lineWidth: 11, lineCap: .round, lineJoin: .round))
      .frame(width: 96, height: 96, alignment: .topLeading)
    }
    .frame(width: 96, height: 96)
    .shadow(color: Self.shadow.opacity(0.18), radius: 8, y: 10)
    .offset(x: 148, y: 48)
  }

  private var sparkles: some View {
    let fill = LinearGradient(
      colors: [Color(hex: 0x9FE3DF), Color(hex: 0x1FA3A1)], startPoint: .topLeading,
      endPoint: .bottomTrailing)
    return ZStack(alignment: .topLeading) {
      sparkle(center: CGPoint(x: 58, y: 64), halfWidth: 20, halfHeight: 20).fill(fill)
      sparkle(center: CGPoint(x: 238, y: 203), halfWidth: 13, halfHeight: 13).fill(fill)
      Circle().fill(Color(hex: 0x9FE3DF)).frame(width: 10, height: 10).offset(x: 91, y: 53)
      Circle().fill(Color(hex: 0x9FE3DF)).frame(width: 8, height: 8).offset(x: 254, y: 146)
    }
    .frame(width: 280, height: 280, alignment: .topLeading)
    .shadow(color: Self.shadow.opacity(0.16), radius: 4, y: 5)
  }

  /// 네 꼭짓점 반짝이(시안의 곡선 네 개)
  private func sparkle(center: CGPoint, halfWidth: CGFloat, halfHeight: CGFloat) -> Path {
    let (x, y) = (center.x, center.y)
    let (w, h) = (halfWidth, halfHeight)
    let near = 0.1
    var path = Path()
    path.move(to: CGPoint(x: x, y: y - h))
    path.addCurve(
      to: CGPoint(x: x + w, y: y), control1: CGPoint(x: x + w * 0.1, y: y - h * 0.3),
      control2: CGPoint(x: x + w * 0.7, y: y - h * near))
    path.addCurve(
      to: CGPoint(x: x, y: y + h), control1: CGPoint(x: x + w * 0.7, y: y + h * near),
      control2: CGPoint(x: x + w * 0.1, y: y + h * 0.3))
    path.addCurve(
      to: CGPoint(x: x - w, y: y), control1: CGPoint(x: x - w * 0.1, y: y + h * 0.3),
      control2: CGPoint(x: x - w * 0.7, y: y + h * near))
    path.addCurve(
      to: CGPoint(x: x, y: y - h), control1: CGPoint(x: x - w * 0.7, y: y - h * near),
      control2: CGPoint(x: x - w * 0.1, y: y - h * 0.3))
    path.closeSubpath()
    return path
  }
}

extension Color {
  fileprivate init(hex: UInt32) {
    self.init(
      red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255)
  }
}

#Preview {
  QueueEndArt().padding()
}
