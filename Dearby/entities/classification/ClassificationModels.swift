import Foundation

// 직무 · 직급 분류 응답 모델(서버 job-category.md · rank-category.md). 두 분류는 같은 모양의 나무라 한 모델을 쓴다.
// 이름은 요청의 `Accept-Language`로 고른 글 하나다. `APIClient`가 모든 요청에 `ko`를 붙인다(앱 문구가 한국어뿐인 동안)

/// 분류 한 노드의 언어별 이름. 한국어는 늘 있고 영어는 없을 수 있다
nonisolated struct ClassificationNames: Decodable, Hashable, Sendable {
  let ko: String?
  let en: String?
}

/// 분류 나무의 노드(`GET /v1/job-categories` · `GET /v1/rank-categories`의 `items`와 `children`).
/// 노드에는 부모가 없고 부모는 중첩으로 안다. `aliases`는 검색용 별칭이다
nonisolated struct ClassificationNode: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let names: ClassificationNames?
  let aliases: [String]
  let children: [ClassificationNode]

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    names = try container.decodeIfPresent(ClassificationNames.self, forKey: .names)
    aliases = try container.decodeIfPresent([String].self, forKey: .aliases) ?? []
    children = try container.decodeIfPresent([ClassificationNode].self, forKey: .children) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, names, aliases, children
  }
}

/// `GET /v1/job-categories` · `GET /v1/rank-categories`의 본문
nonisolated struct ClassificationTree: Decodable, Sendable {
  let items: [ClassificationNode]
}

/// 조상 사슬의 한 칸
nonisolated struct ClassificationAncestor: Decodable, Hashable, Sendable {
  let id: String
  let name: String
}

/// 프로필 응답이 싣는 고른 분류(`currentJobs[].job` · `currentJobs[].rank` · `desiredJobs[]`).
/// `ancestors`는 맨 위부터 바로 위 부모까지다
nonisolated struct ClassificationRef: Decodable, Hashable, Identifiable, Sendable {
  let id: String
  let name: String
  let ancestors: [ClassificationAncestor]

  init(id: String, name: String, ancestors: [ClassificationAncestor] = []) {
    self.id = id
    self.name = name
    self.ancestors = ancestors
  }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decode(String.self, forKey: .name)
    ancestors =
      try container.decodeIfPresent([ClassificationAncestor].self, forKey: .ancestors) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, ancestors
  }
}
