import SwiftUI

/// 아이콘과 글을 좁은 간격(6)으로 붙이는 `Label` 모양. 스크롤 화면 안의 기본 `Label`은 아이콘 칸을 넓게 잡아 글이 멀어진다
struct DearbyInlineLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 6) {
      configuration.icon
      configuration.title
    }
  }
}

extension LabelStyle where Self == DearbyInlineLabelStyle {
  static var dearbyInline: DearbyInlineLabelStyle { DearbyInlineLabelStyle() }
}
