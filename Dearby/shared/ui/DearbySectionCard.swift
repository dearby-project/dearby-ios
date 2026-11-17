import SwiftUI

/// 화면 안 묶음 하나를 담는 카드(시안 `.sect`): 흰 면 + 부드러운 그림자, 모서리 16, 안쪽 위아래 18 · 좌우 20, 제목 15/600.
/// 프로그램 · 조직 화면의 모집 중 · 프로그램 · 하위 조직 같은 묶음이 쓴다. `ScrollView` 안에 놓고 묶음 사이는 28이다
struct DearbySectionCard<Content: View>: View {
  var title: String?
  @ViewBuilder let content: Content

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let title {
        Text(title)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
          .accessibilityAddTraits(.isHeader)
      }
      content
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .dearbyCardSurface(cornerRadius: DearbyRadius.section)
  }
}

/// 카드 안 간결 행 사이의 선(0.5pt, 글 열 왼쪽 76부터)
struct DearbyCardRowDivider: View {
  var body: some View {
    Rectangle()
      .fill(Color(.divider))
      .frame(height: 0.5)
      .padding(.leading, 76)
      .accessibilityHidden(true)
  }
}

extension View {
  /// 카드 안에서 누르는 행: 눌린 동안 면이 한 단계 진해진다(`List` 줄의 기본 강조를 대신한다)
  func dearbyCardRowLink() -> some View {
    buttonStyle(.dearbyPress(cornerRadius: DearbyRadius.control))
  }
}
