import SwiftUI

/// 비어 있거나 실패했을 때 화면 가운데에 보이는 안내(제목 + 설명 + 동작). SwiftUI의 `ContentUnavailableView`는 환경 글꼴을 받지 않고 시스템 글꼴로 그려서
/// (2026-11-17 시뮬레이터에서 확인), 같은 이름과 같은 사용법의 이 부품이 앱 모듈 안에서 그것을 대신한다(모듈 안의 타입이 SwiftUI의 같은 이름보다 먼저 잡힌다).
/// 제목은 `headline`, 설명은 `body` 보조색, 아이콘은 44이고 동작(`actions`)은 부르는 쪽이 모양을 정한다
struct ContentUnavailableView<Label: View, Description: View, Actions: View>: View {
  private let label: Label
  private let description: Description
  private let actions: Actions

  init(
    @ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description,
    @ViewBuilder actions: () -> Actions
  ) {
    self.label = label()
    self.description = description()
    self.actions = actions()
  }

  var body: some View {
    VStack(spacing: 8) {
      label.labelStyle(DearbyUnavailableLabelStyle())
      description
        .dearbyText(.body)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)
      actions.padding(.top, 8)
    }
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

extension ContentUnavailableView where Description == EmptyView, Actions == EmptyView {
  init(@ViewBuilder label: () -> Label) {
    self.init(label: label, description: { EmptyView() }, actions: { EmptyView() })
  }
}

extension ContentUnavailableView where Actions == EmptyView {
  init(@ViewBuilder label: () -> Label, @ViewBuilder description: () -> Description) {
    self.init(label: label, description: description, actions: { EmptyView() })
  }
}

extension ContentUnavailableView where Description == EmptyView {
  init(@ViewBuilder label: () -> Label, @ViewBuilder actions: () -> Actions) {
    self.init(label: label, description: { EmptyView() }, actions: actions)
  }
}

extension ContentUnavailableView
where Label == SwiftUI.Label<Text, Image>, Description == EmptyView, Actions == EmptyView {
  init(_ title: String, systemImage: String) {
    self.init(
      label: { SwiftUI.Label(title, systemImage: systemImage) }, description: { EmptyView() },
      actions: { EmptyView() })
  }
}

extension ContentUnavailableView
where Label == SwiftUI.Label<Text, Image>, Description == Text, Actions == EmptyView {
  init(_ title: String, systemImage: String, description: Text?) {
    self.init(
      label: { SwiftUI.Label(title, systemImage: systemImage) },
      description: { description ?? Text("") }, actions: { EmptyView() })
  }

  /// 검색 결과가 없을 때(시스템 `ContentUnavailableView.search(text:)`와 같은 글)
  static func search(text: String) -> ContentUnavailableView {
    ContentUnavailableView(
      "검색 결과 없음", systemImage: "magnifyingglass",
      description: Text("‘\(text)’에 대한 새 검색을 시도하세요."))
  }
}

/// 위에 아이콘, 아래에 제목
private struct DearbyUnavailableLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    VStack(spacing: 12) {
      configuration.icon
        .font(.system(size: 44))
        .foregroundStyle(Color(.textSecondary))
      configuration.title
        .dearbyText(.headline)
        .foregroundStyle(Color(.textPrimary))
        .multilineTextAlignment(.center)
    }
  }
}
