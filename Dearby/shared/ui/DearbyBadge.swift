import SwiftUI

/// 배지(웹 디자인 시스템 Badge): 높이 24 캡슐에 12/700. 누를 수 없는 표시이고, 같은 모양을 화면마다 다시 그리지 않고 이것을 쓴다.
/// 큰 글씨에서는 글자와 함께 높이가 늘어난다
struct DearbyBadge: View {
  enum Kind {
    /// 청록 채움 + 흰 글자: D-day, 남은 시간
    case primary
    /// 민트 면 + 민트 위 청록 글자: 개수, `출시`
    case mint
    /// 투명한 바탕 + 1pt 선 + 보조 글자(카드 위에서도 그 면이 비친다): 모집 상태, `직접 입력`
    case muted
    /// 옅은 위험색 면 + 위험색 글자: `취소`
    case danger
  }

  let text: String
  var kind = Kind.primary
  /// 글자 앞 SF Symbol
  var systemImage: String?

  init(_ text: String, kind: Kind = .primary, systemImage: String? = nil) {
    self.text = text
    self.kind = kind
    self.systemImage = systemImage
  }

  var body: some View {
    HStack(spacing: 4) {
      if let systemImage {
        Image(systemName: systemImage).accessibilityHidden(true)
      }
      Text(text)
    }
    .font(.dearby(.badge))
    .foregroundStyle(foreground)
    .lineLimit(1)
    .padding(.horizontal, 10)
    .frame(minHeight: 24)
    .background(fill, in: .capsule)
    .overlay {
      if kind == .muted { Capsule().strokeBorder(Color(.divider), lineWidth: 1) }
    }
    .fixedSize()
  }

  private var fill: Color {
    switch kind {
    case .primary: Color(.tealFill)
    case .mint: Color(.tealSoft)
    case .muted: .clear
    case .danger: Color(.danger).opacity(0.12)
    }
  }

  private var foreground: Color {
    switch kind {
    case .primary: .white
    case .mint: Color(.mintForeground)
    case .muted: Color(.textSecondary)
    case .danger: Color(.danger)
    }
  }
}

#Preview {
  HStack(spacing: 6) {
    DearbyBadge("D-6")
    DearbyBadge("모집 중 3", kind: .mint)
    DearbyBadge("모집 중", kind: .muted)
    DearbyBadge("11월 9일 마감", systemImage: "flag")
  }
  .padding()
  .background(Color(.screenBackground))
}
