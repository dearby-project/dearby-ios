import Foundation
import Observation

/// 직급 고르기(시안 "직급 고르기")의 묶음 만들기. 하나를 고른다.
/// 조직 id가 있으면 그 조직에서 쓸 직급(`GET /v1/organizations/{id}/rank-categories`)을 위에 먼저 보이고(제목이 곧 출처: `○○에서 쓰는 직급`,
/// 종류 기본값이면 갈래 이름),
/// 그 아래 `다른 직급`에 갈래마다 소제목으로 나머지를 모두 보인다(위 묶음에 나온 줄만 뺀다: 갈래 전체가 위에 나왔으면 그 갈래가 통째로 빠지고,
/// 조직에 잎 하나만 붙었으면 같은 갈래의 나머지 직급은 남아 그 조직에서도 고를 수 있다). 쓸 직급이 없거나(null) 못 받았거나
/// 조직을 이름으로 더하는 중(id 없음)이면 위 묶음 없이 갈래마다 묶음으로 전체를 보인다.
/// 갈래(맨 위 노드)는 소제목이라 고르지 않는다. 자식이 없는 맨 위 노드(운영자가 잎 하나만 붙인 경우)는 고를 수 있는 줄이다.
/// 검색은 이름과 별칭으로 전체 나무에서 찾는다(위쪽 사슬로 갈래를 가른다)
@Observable
final class RankPickerModel {
  struct Block: Identifiable {
    /// 갈래 이름(소제목). 없으면 `nil`
    let title: String?
    let rows: [ClassificationPickerModel.Row]

    var id: String { title ?? rows.first?.id ?? "" }
  }

  /// 위에 먼저 보이는 조직의 직급: 제목 · 줄
  struct Own {
    let title: String
    let rows: [ClassificationPickerModel.Row]
  }

  /// 고르기 · 검색 · 나무 불러오기를 맡는 하나 고르기 모델
  let picker: ClassificationPickerModel
  /// 조직의 쓸 직급. 조직 id가 없으면 `nil`
  let scope: OrganizationRankStore?

  init(organizationID: String?, current: ClassificationRef?) {
    picker = ClassificationPickerModel(
      kind: .rank, selection: current.map { [$0] } ?? [], limit: 1)
    scope = organizationID.map(OrganizationRankStore.init)
  }

  var own: Own? {
    guard case .loaded(let ranks) = scope?.status, let root = ranks.rankCategory,
      let title = ranks.sourceText
    else { return nil }
    return Own(title: title, rows: Self.rows(of: root))
  }

  /// 검색어가 없을 때 아래에 보이는 갈래 묶음들. 위 묶음에 나온 줄은 뺀다(남은 줄이 없는 갈래는 묶음째 뺀다)
  var others: [Block] {
    let shown = Set(own?.rows.map(\.id) ?? [])
    return picker.tree.roots.compactMap { root in
      let rows = Self.rows(of: root).filter { !shown.contains($0.id) }
      return rows.isEmpty ? nil : Block(title: root.children.isEmpty ? nil : root.name, rows: rows)
    }
  }

  /// 검색 결과(갈래 소제목은 뺀다)
  var found: [ClassificationPickerModel.Row] {
    ClassificationSearch.matches(picker.trimmedQuery, in: picker.tree.roots)
      .filter { !($0.ancestors.isEmpty && !$0.node.children.isEmpty) }
      .map { ClassificationPickerModel.Row(match: $0, depth: 0) }
  }

  /// 갈래 아래 줄(갈래 자신은 소제목이라 뺀다). 자식이 없으면 그 노드 하나가 줄이다
  private static func rows(of root: ClassificationNode) -> [ClassificationPickerModel.Row] {
    let all = ClassificationSearch.flatten([root])
    let shown = root.children.isEmpty ? all : Array(all.dropFirst())
    let base = root.children.isEmpty ? 0 : 1
    return shown.map { ClassificationPickerModel.Row(match: $0.match, depth: $0.depth - base) }
  }
}
