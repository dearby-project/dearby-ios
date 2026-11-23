import Foundation

// 지역 API의 응답 모델(서버 region-field.md "지역 목록의 활동 수"): `GET /v1/regions`

/// 시 · 도 안의 시 · 군 · 구. `code`("서울 관악구")는 `region` 쿼리에 그대로 넣는다
nonisolated struct RegionCity: Decodable, Hashable, Identifiable, Sendable {
  let code: String
  let name: String
  let activityCount: Int
  /// 그 시 · 시 · 군 · 구로 거른 목록의 줄 수(시리즈, 지난 시리즈 포함). 서버가 안 주면 `activityCount`
  let programCount: Int

  var id: String { code }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    code = try container.decode(String.self, forKey: .code)
    name = try container.decode(String.self, forKey: .name)
    activityCount = try container.decodeIfPresent(Int.self, forKey: .activityCount) ?? 0
    programCount = try container.decodeIfPresent(Int.self, forKey: .programCount) ?? activityCount
  }

  private enum CodingKeys: String, CodingKey {
    case code, name, activityCount, programCount
  }
}

/// 시 · 도(`code`는 약칭 "서울" · "충북"). `activityCount`는 공개 목록에 나오는 활동 가운데 그 시 · 도에 위치가 있는 것의 수다
nonisolated struct Region: Decodable, Hashable, Identifiable, Sendable {
  let code: String
  let activityCount: Int
  /// 그 시 · 도로 거른 목록의 줄 수(시리즈, 지난 시리즈 포함). 서버가 안 주면 `activityCount`
  let programCount: Int
  let cities: [RegionCity]

  var id: String { code }

  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    code = try container.decode(String.self, forKey: .code)
    activityCount = try container.decodeIfPresent(Int.self, forKey: .activityCount) ?? 0
    programCount = try container.decodeIfPresent(Int.self, forKey: .programCount) ?? activityCount
    cities = try container.decodeIfPresent([RegionCity].self, forKey: .cities) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case code, activityCount, programCount, cities
  }
}

nonisolated struct RegionList: Decodable, Sendable {
  let items: [Region]
}

/// 지역으로 찾기의 조건. 하나만 고른다
nonisolated enum RegionChoice: Hashable, Sendable {
  case nearby
  case online
  /// 시 · 도 코드
  case province(String)
}

/// 지역으로 찾기의 글과 쿼리
nonisolated enum RegionLabels {
  static let radii = [3, 10, 30]
  static let defaultRadius = 10

  /// 줄마다 보이는 거리: `1.2km`
  static func distance(_ km: Double) -> String {
    String(format: "%.1fkm", km)
  }

  /// 다음으로 넓은 반경(마지막이면 nil)
  static func widerRadius(than radius: Int) -> Int? {
    radii.first { $0 > radius }
  }

  /// 소수 셋째 자리(약 110m)로 줄인 `near` 값. 서버 로그와 프록시 접근 로그에 정확한 위치가 남지 않게 보내기 전에 줄인다
  static func near(latitude: Double, longitude: Double) -> String {
    String(format: "%.3f,%.3f", latitude, longitude)
  }
}
