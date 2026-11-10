import Foundation

/// 빌드 설정에서 온 서버 주소. 값은 `Config/Debug.xcconfig`·`Config/Release.xcconfig`의
/// `DEARBY_API_ORIGIN`·`DEARBY_WEB_ORIGIN`이 Info.plist(`DearbyAPIOrigin`·`DearbyWebOrigin`)로 들어온다.
/// 주소가 없거나 잘못됐으면 빌드 설정 실수라 실행하자마자 멈춘다(엉뚱한 서버로 요청이 나가는 것보다 낫다).
nonisolated struct AppConfig: Sendable {
  /// API 서버(스킴·호스트·포트까지. 요청 경로는 `/v1/...`을 그대로 적는다)
  let apiOrigin: URL
  /// 웹(공유·교환 링크를 만들 때)
  let webOrigin: URL
  /// App Store의 앱 id(숫자). 비어 있으면 스토어 리뷰 줄을 숨긴다
  let appStoreID: String?

  static let current = AppConfig(infoDictionary: Bundle.main.infoDictionary ?? [:])

  init(infoDictionary: [String: Any]) {
    apiOrigin = Self.origin(for: "DearbyAPIOrigin", in: infoDictionary)
    webOrigin = Self.origin(for: "DearbyWebOrigin", in: infoDictionary)
    appStoreID = (infoDictionary["DearbyAppStoreID"] as? String).flatMap {
      !$0.isEmpty && $0.allSatisfy({ $0.isASCII && $0.isNumber }) ? $0 : nil
    }
  }

  private static func origin(for key: String, in infoDictionary: [String: Any]) -> URL {
    guard let value = infoDictionary[key] as? String,
      let url = URL(string: value),
      let scheme = url.scheme, ["http", "https"].contains(scheme),
      url.host() != nil, url.path().isEmpty || url.path() == "/"
    else {
      fatalError("\(key)가 없거나 주소 모양이 아닙니다(스킴과 호스트까지만): \(infoDictionary[key] ?? "없음")")
    }
    #if !DEBUG
      precondition(scheme == "https", "\(key)는 Release에서 https여야 합니다: \(value)")
    #endif
    return url
  }
}
