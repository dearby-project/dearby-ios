import SwiftUI

/// 분류 나무 고르기(직무): 검색창 → 맨 위 분류마다 묶음(들여쓴 줄, 오른쪽 라디오 · 체크) → 아래 `고르기`.
/// 검색어가 있으면 맞는 줄만 평평하게 보이고 이름 아래에 위쪽 분류 사슬을 붙여 같은 이름을 가른다.
/// 하나를 고르는 곳은 눌러서 고르고 맨 위 `선택 안 함`으로 비우며, 여럿은 `limit`개까지 체크하고 다시 눌러 뺀다
struct ClassificationPickerView: View {
  @Environment(SessionStore.self) private var session
  @State private var model: ClassificationPickerModel
  let title: String
  let searchPrompt: String
  let onPick: ([ClassificationRef]) -> Void

  init(
    title: String, searchPrompt: String, model: ClassificationPickerModel,
    onPick: @escaping ([ClassificationRef]) -> Void
  ) {
    self.title = title
    self.searchPrompt = searchPrompt
    _model = State(initialValue: model)
    self.onPick = onPick
  }

  var body: some View {
    ScrollView {
      content
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.top, 12)
    }
    .scrollDismissesKeyboard(.interactively)
    .background(Color(.screenBackground))
    .searchable(
      text: $model.query, placement: .navigationBarDrawer(displayMode: .always),
      prompt: searchPrompt
    )
    .task { await model.tree.load(using: session) }
    .safeAreaInset(edge: .bottom) {
      DearbyBottomCTAButton(title: "고르기", isEnabled: model.hasChanges) {
        onPick(model.selection)
      }
    }
    .dearbyLeadingTitle(title)
  }

  @ViewBuilder
  private var content: some View {
    ClassificationTreeContent(store: model.tree) {
      if model.isSearching, model.groups.isEmpty {
        ContentUnavailableView.search(text: model.trimmedQuery)
      } else {
        VStack(spacing: 0) {
          if model.isSingle, !model.isSearching { ClassificationNoneRow(model: model) }
          ForEach(model.groups) { group in
            DearbyGroup {
              ForEach(group.rows) { row in
                ClassificationRowButton(row: row, model: model, showsPath: model.isSearching)
              }
            }
            .padding(.bottom, 12)
          }
        }
      }
    }
  }
}

/// 분류 나무를 받는 동안 · 받지 못했을 때의 화면. 받으면 `loaded`를 보인다(직무 고르기와 직급 고르기가 함께 쓴다)
struct ClassificationTreeContent<Loaded: View>: View {
  @Environment(SessionStore.self) private var session
  let store: ClassificationTreeStore
  @ViewBuilder let loaded: Loaded

  var body: some View {
    switch store.status {
    case .loading:
      ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
    case .failed(let message):
      ContentUnavailableView {
        Label(message, systemImage: "wifi.exclamationmark")
      } actions: {
        Button("다시 불러오기") { Task { await store.load(using: session) } }
          .buttonStyle(.borderedProminent)
      }
    case .loaded:
      loaded
    }
  }
}

/// 하나를 고르는 고르기의 맨 위 `선택 안 함` 줄(고른 값을 비운다)
struct ClassificationNoneRow: View {
  let model: ClassificationPickerModel

  var body: some View {
    let isSelected = model.selection.isEmpty
    DearbyGroup {
      Button {
        model.clear()
      } label: {
        DearbyGroupRow {
          Text("선택 안 함")
            .font(.dearby(.body))
            .foregroundStyle(Color(.textPrimary))
        } trailing: {
          DearbyRadio(isSelected: isSelected)
        }
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    .padding(.bottom, 12)
  }
}

/// 분류 한 줄: 이름(들여쓰기 | 검색 결과면 위쪽 사슬) + 선택 표시. 여럿 고르는데 가득 찼으면 안 고른 줄은 흐리게 막는다
struct ClassificationRowButton: View {
  let row: ClassificationPickerModel.Row
  let model: ClassificationPickerModel
  var showsPath = false

  /// 여럿 고르는데 가득 찼고 이 줄은 고르지 않았다
  private var isBlocked: Bool { !model.isSingle && model.isFull && !model.isSelected(row) }

  private var spoken: String {
    guard showsPath, !row.match.ancestors.isEmpty else { return row.match.node.name }
    return "\(row.match.node.name), \(row.match.ancestors.map(\.name).joined(separator: " › "))"
  }

  var body: some View {
    let isSelected = model.isSelected(row)
    Button {
      model.toggle(row)
    } label: {
      DearbyGroupRow {
        VStack(alignment: .leading, spacing: 1) {
          Text(row.match.node.name)
            .font(row.depth == 0 && !showsPath ? .dearby(.innerTitle) : .dearby(.body))
            .foregroundStyle(Color(.textPrimary))
            .lineLimit(1)
          if showsPath, !row.match.ancestors.isEmpty {
            Text(row.match.ancestors.map(\.name).joined(separator: " › "))
              .font(.dearby(.caption))
              .foregroundStyle(Color(.textSecondary))
              .lineLimit(1)
          }
        }
        .padding(.vertical, showsPath ? 8 : 0)
        .padding(.leading, CGFloat(row.depth) * 16)
      } trailing: {
        if model.isSingle {
          DearbyRadio(isSelected: isSelected)
        } else {
          DearbyCheck(isSelected: isSelected)
        }
      }
    }
    .buttonStyle(.plain)
    .disabled(isBlocked)
    .opacity(isBlocked ? 0.4 : 1)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(spoken)
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}
