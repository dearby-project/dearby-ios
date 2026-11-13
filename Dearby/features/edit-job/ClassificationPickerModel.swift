import Foundation
import Observation

/// 분류 나무(직무 · 직급) 고르기의 검색 · 고른 값. 하나(`limit` 1) 또는 여럿을 고른다. 여럿은 한 번 더 누르면 빼고, 하나는 `선택 안 함`으로 비운다.
/// 검색은 받아 둔 나무 안에서 이름과 별칭으로 거른다
@Observable
final class ClassificationPickerModel {
  struct Row: Identifiable {
    let match: ClassificationSearch.Match
    /// 묶음 안에서 들여쓰는 단계(검색 결과는 0)
    let depth: Int

    var id: String { match.id }
  }

  struct Group: Identifiable {
    let rows: [Row]

    var id: String { rows.first?.id ?? "" }
  }

  let tree: ClassificationTreeStore
  var query = ""
  let limit: Int
  private(set) var selection: [ClassificationRef]
  private let original: [String]

  init(kind: ClassificationTreeStore.Kind, selection: [ClassificationRef], limit: Int) {
    tree = ClassificationTreeStore(kind: kind)
    self.selection = selection
    original = selection.map(\.id)
    self.limit = limit
  }

  var isSingle: Bool { limit == 1 }
  var hasChanges: Bool { selection.map(\.id) != original }
  var isFull: Bool { selection.count >= limit }
  var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
  var isSearching: Bool { !trimmedQuery.isEmpty }

  func isSelected(_ row: Row) -> Bool {
    selection.contains { $0.id == row.id }
  }

  /// 하나 고르는 곳의 `선택 안 함`
  func clear() {
    selection = []
  }

  func toggle(_ row: Row) {
    if let index = selection.firstIndex(where: { $0.id == row.id }) {
      // 하나를 고르는 곳은 고른 줄을 다시 눌러도 그대로고, 비우려면 `선택 안 함`을 누른다
      if !isSingle { selection.remove(at: index) }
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
        .map { Row(match: $0, depth: 0) }
      return rows.isEmpty ? [] : [Group(rows: rows)]
    }
    return tree.roots.map { root in
      Group(
        rows: ClassificationSearch.flatten([root]).map { Row(match: $0.match, depth: $0.depth) })
    }
  }
}
