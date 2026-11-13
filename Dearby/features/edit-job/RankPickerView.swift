import SwiftUI

/// 직급 고르기(시안 "직급 고르기"): 맨 위 검색창 → `○○에서 쓰는 직급`(출처 줄 + 줄) → `다른 직급`(갈래마다 소제목 + 줄) → 아래 `고르기`.
/// 하나를 고르고(한 번 더 누르면 뺀다) `고르기`를 누르면 `onPick`으로 돌려준다(`nil` = 직급 없음)
struct RankPickerView: View {
  @Environment(SessionStore.self) private var session
  @State private var model: RankPickerModel
  let onPick: (ClassificationRef?) -> Void

  init(model: RankPickerModel, onPick: @escaping (ClassificationRef?) -> Void) {
    _model = State(initialValue: model)
    self.onPick = onPick
  }

  var body: some View {
    ScrollView {
      content
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.bottom, 12)
    }
    .scrollDismissesKeyboard(.interactively)
    .background(Color(.screenBackground))
    .searchable(
      text: Binding(get: { model.picker.query }, set: { model.picker.query = $0 }),
      placement: .navigationBarDrawer(displayMode: .always), prompt: "직급 검색"
    )
    .task { await model.picker.tree.load(using: session) }
    // 조직의 직급은 못 받아도 전체 나무로 고를 수 있으니 서로 기다리지 않는다
    .task { await model.scope?.load(using: session) }
    .safeAreaInset(edge: .bottom) {
      DearbyBottomCTAButton(title: "고르기", isEnabled: model.picker.hasChanges) {
        onPick(model.picker.selection.first)
      }
    }
    .dearbyLeadingTitle("직급")
  }

  @ViewBuilder
  private var content: some View {
    ClassificationTreeContent(store: model.picker.tree) {
      if model.picker.isSearching {
        searchResults
      } else {
        browse
      }
    }
  }

  @ViewBuilder
  private var searchResults: some View {
    let rows = model.found
    if rows.isEmpty {
      ContentUnavailableView.search(text: model.picker.trimmedQuery)
    } else {
      DearbyGroup {
        ForEach(rows) { row in
          ClassificationRowButton(row: row, model: model.picker, showsPath: true)
        }
      }
      .padding(.top, 12)
    }
  }

  @ViewBuilder
  private var browse: some View {
    let own = model.own
    VStack(spacing: 0) {
      ClassificationNoneRow(model: model.picker)
      if let own {
        VStack(alignment: .leading, spacing: 2) {
          Text(own.title)
            .font(.dearby(.headline))
            .foregroundStyle(Color(.textPrimary))
            .accessibilityAddTraits(.isHeader)
          if let note = own.note {
            Text(note).font(.dearby(.caption)).foregroundStyle(Color(.textSubdued))
          }
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        DearbyGroup {
          ForEach(own.rows) { row in
            ClassificationRowButton(row: row, model: model.picker)
          }
        }
        Text("다른 직급")
          .font(.dearby(.headline))
          .foregroundStyle(Color(.textPrimary))
          .padding(.horizontal, 16)
          .padding(.top, 28)
          .frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityAddTraits(.isHeader)
      }
      ForEach(model.others) { block in
        if let title = block.title { DearbyGroupTitle(title) }
        DearbyGroup {
          ForEach(block.rows) { row in
            ClassificationRowButton(row: row, model: model.picker)
          }
        }
        .padding(.top, block.title == nil ? 12 : 0)
      }
    }
  }
}
