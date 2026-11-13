import Foundation

/// 받아 둔 분류 나무 안의 검색(서버 검색 API는 없다, job-category.md "별칭과 검색").
/// 이름(지금 언어 · 한국어 · 영어)과 별칭에 검색어가 든 노드를 나무 순서(깊이 우선)로 돌려주고, 같은 이름이 여러 곳에 있어도 가려 고를 수 있게
/// 조상 사슬을 함께 준다
nonisolated enum ClassificationSearch {
  struct Match: Identifiable, Hashable, Sendable {
    let node: ClassificationNode
    /// 맨 위부터 바로 위 부모까지
    let ancestors: [ClassificationAncestor]

    var id: String { node.id }

    /// 고른 분류로 읽는 값
    var ref: ClassificationRef {
      ClassificationRef(id: node.id, name: node.name, ancestors: ancestors)
    }
  }

  static func matches(_ query: String, in roots: [ClassificationNode]) -> [Match] {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return [] }
    var found: [Match] = []
    collect(roots, ancestors: [], query: query, into: &found)
    return found
  }

  /// 나무를 깊이 우선으로 펴서 줄 목록으로(검색어 없이 둘러볼 때). `depth`는 맨 위가 0
  static func flatten(_ roots: [ClassificationNode]) -> [(match: Match, depth: Int)] {
    var rows: [(match: Match, depth: Int)] = []
    func walk(_ nodes: [ClassificationNode], ancestors: [ClassificationAncestor]) {
      for node in nodes {
        rows.append((Match(node: node, ancestors: ancestors), ancestors.count))
        walk(
          node.children,
          ancestors: ancestors + [ClassificationAncestor(id: node.id, name: node.name)])
      }
    }
    walk(roots, ancestors: [])
    return rows
  }

  private static func collect(
    _ nodes: [ClassificationNode], ancestors: [ClassificationAncestor], query: String,
    into found: inout [Match]
  ) {
    for node in nodes {
      if isMatch(node, query: query) { found.append(Match(node: node, ancestors: ancestors)) }
      collect(
        node.children,
        ancestors: ancestors + [ClassificationAncestor(id: node.id, name: node.name)],
        query: query, into: &found)
    }
  }

  private static func isMatch(_ node: ClassificationNode, query: String) -> Bool {
    let texts = [node.name, node.names?.ko, node.names?.en].compactMap { $0 } + node.aliases
    return texts.contains { $0.localizedStandardContains(query) }
  }
}
