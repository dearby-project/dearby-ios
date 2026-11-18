import SwiftUI

/// 화면 안 묶음 하나를 담는 카드(시안 `.sect`): 흰 면 + 부드러운 그림자, 모서리 16, 안쪽 위아래 18 · 좌우 20, 제목 15/600(오른쪽 끝에 단추 자리).
/// 프로그램 · 조직 화면의 모집 중 · 프로그램 · 하위 조직 같은 묶음이 쓴다. `ScrollView` 안에 놓고 묶음 사이는 28이다.
/// `List` 화면(활동 상세)에서는 `DearbyListCard`가 이것을 한 줄로 놓는다
struct DearbySectionCard<Trailing: View, Content: View>: View {
  var title: String?
  @ViewBuilder let trailing: Trailing
  @ViewBuilder let content: Content

  init(
    title: String? = nil, @ViewBuilder trailing: () -> Trailing,
    @ViewBuilder content: () -> Content
  ) {
    self.title = title
    self.trailing = trailing()
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      if let title {
        // 제목 줄 오른쪽에 44pt 아이콘 단추가 올 수 있어 가운데 맞춤이다(단추는 `.padding(.vertical, -10)`으로 제목 줄을 키우지 않게 당겨 쓴다)
        HStack(alignment: .center) {
          Text(title)
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .accessibilityAddTraits(.isHeader)
          Spacer(minLength: 8)
          trailing
        }
      }
      content
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 18)
    .frame(maxWidth: .infinity, alignment: .leading)
    .dearbyCardSurface(cornerRadius: DearbyRadius.section)
  }
}

extension DearbySectionCard where Trailing == EmptyView {
  init(title: String? = nil, @ViewBuilder content: () -> Content) {
    self.init(title: title, trailing: { EmptyView() }, content: content)
  }
}

/// `List` 안에서 한 줄(행)로 놓이는 카드 묶음: 예전 `Section { 줄들 } header: { 제목 }` 자리에 쓴다. 줄 구분선은 숨기고 줄 안의 내용은 카드 안에 세로로 쌓인다
struct DearbyListCard<Trailing: View, Content: View>: View {
  let title: String
  @ViewBuilder let trailing: Trailing
  @ViewBuilder let content: Content

  var body: some View {
    DearbySectionCard(title: title, trailing: { trailing }, content: { content })
      .padding(.vertical, 6)
      .listRowInsets(.dearbyRow)
      .listRowSeparator(.hidden)
  }
}

extension DearbyListCard where Trailing == EmptyView {
  init(title: String, @ViewBuilder content: () -> Content) {
    self.init(title: title, trailing: { EmptyView() }, content: content)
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
