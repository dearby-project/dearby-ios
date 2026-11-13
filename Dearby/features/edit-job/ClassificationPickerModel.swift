import Foundation
import Observation

/// 분류 나무(직무 · 직급) 고르기의 검색 · 고른 값. 하나(`limit` 1) 또는 여럿을 고른다. 한 번 더 누르면 뺀다.
/// 검색은 받아 둔 나무 안에서 이름과 별칭으로 거른다. 맨 위 노드를 소제목으로 쓰는 나무(`rootsAreHeaders`, 직급의 갈래)는
/// 자식이 있는 맨 위 노드를 묶음 제목으로만 쓰고 고르지 않으며, 자식이 없는 맨 위 노드는 고를 수 있는 줄이다
@Observable
final class ClassificationPickerModel {
  struct Row: Identifiable {
    let match: ClassificationSearch.Match
    /// 묶음 안에서 들여쓰는 단계(검색 결과는 0)
    let depth: Int

    var id: String { match.id }
  }

  struct Group: Identifiable {
    /// 묶음 제목(소제목으로 쓰는 맨 위 노드의 이름). 없으면 `nil`
    let title: String?
    let rows: [Row]

    var id: String { title ?? rows.first?.id ?? "" }
  }

  let tree: ClassificationTreeStore
  var query = ""
  let limit: Int
  private let rootsAreHeaders: Bool
  private(set) var selection: [ClassificationRef]
  private let original: [String]

  init(
    kind: ClassificationTreeStore.Kind, selection: [ClassificationRef], limit: Int,
    rootsAreHeaders: Bool = false
  ) {
    tree = ClassificationTreeStore(kind: kind)
    self.selection = selection
    original = selection.map(\.id)
    self.limit = limit
    self.rootsAreHeaders = rootsAreHeaders
  }

  var isSingle: Bool { limit == 1 }
  var hasChanges: Bool { selection.map(\.id) != original }
  var isFull: Bool { selection.count >= limit }
  var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
  var isSearching: Bool { !trimmedQuery.isEmpty }

  func isSelected(_ row: Row) -> Bool {
    selection.contains { $0.id == row.id }
  }

  func toggle(_ row: Row) {
    if let index = selection.firstIndex(where: { $0.id == row.id }) {
      selection.remove(at: index)
    } else if isSingle {
      selection = [row.match.ref]
    } else if !isFull {
      selection.append(row.match.ref)
    }
  }

  /// 보이는 줄 묶음. 검색어가 있으면 맞는 줄 하나의 묶음, 없으면 맨 위 노드마다 한 묶음
  var groups: [Group] {
    if isSearching {
      let rows = ClassificationSearch.matches(trimmedQuery, in: tree.roots)
        .filter(isSelectable)
        .map { Row(match: $0, depth: 0) }
      return rows.isEmpty ? [] : [Group(title: nil, rows: rows)]
    }
    return tree.roots.map { root in
      let all = ClassificationSearch.flatten([root])
      if rootsAreHeaders, !root.children.isEmpty {
        return Group(
          title: root.name, rows: all.dropFirst().map { Row(match: $0.match, depth: $0.depth - 1) })
      }
      return Group(title: nil, rows: all.map { Row(match: $0.match, depth: $0.depth) })
    }
  }

  private func isSelectable(_ match: ClassificationSearch.Match) -> Bool {
    !(rootsAreHeaders && match.ancestors.isEmpty && !match.node.children.isEmpty)
  }
}
