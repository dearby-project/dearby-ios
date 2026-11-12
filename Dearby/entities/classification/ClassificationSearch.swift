import Foundation

/// 받아 둔 분류 나무 안의 검색(서버 검색 API는 없다, job-category.md "별칭과 검색").
/// 이름(지금 언어 · 한국어 · 영어)과 별칭에 검색어가 든 노드를 나무 순서(깊이 우선)로 돌려주고, 같은 이름이 여러 곳에 있어도 가려 고를 수 있게
/// 조상 이름 사슬을 함께 준다
nonisolated enum ClassificationSearch {
  struct Match: Identifiable, Hashable, Sendable {
    let node: ClassificationNode
    /// 맨 위부터 바로 위 부모까지의 이름
    let path: [String]

    var id: String { node.id }
  }

  static func matches(_ query: String, in roots: [ClassificationNode]) -> [Match] {
    let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !query.isEmpty else { return [] }
    var found: [Match] = []
    collect(roots, path: [], query: query, into: &found)
    return found
  }

  private static func collect(
    _ nodes: [ClassificationNode], path: [String], query: String, into found: inout [Match]
  ) {
    for node in nodes {
      if isMatch(node, query: query) { found.append(Match(node: node, path: path)) }
      collect(node.children, path: path + [node.name], query: query, into: &found)
    }
  }

  private static func isMatch(_ node: ClassificationNode, query: String) -> Bool {
    let texts = [node.name, node.names?.ko, node.names?.en].compactMap { $0 } + node.aliases
    return texts.contains { $0.localizedStandardContains(query) }
  }
}
