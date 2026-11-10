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
  /// GitHub 연결용 OAuth 앱의 Client ID(공개 값). 비어 있으면 "GitHub 연결하고 가져오기"를 숨긴다
  let githubClientID: String?
  /// 비공개 · 조직 저장소 가져오기용 GitHub App의 Client ID. 비어 있으면 그 버튼을 숨긴다
  let githubAppClientID: String?
  /// GitHub App의 이름(설치 주소 `github.com/apps/<이름>`). 비어 있으면 설치 화면 열기를 숨긴다
  let githubAppName: String?

  static let current = AppConfig(infoDictionary: Bundle.main.infoDictionary ?? [:])

  init(infoDictionary: [String: Any]) {
    apiOrigin = Self.origin(for: "DearbyAPIOrigin", in: infoDictionary)
    webOrigin = Self.origin(for: "DearbyWebOrigin", in: infoDictionary)
    appStoreID = (infoDictionary["DearbyAppStoreID"] as? String).flatMap {
      !$0.isEmpty && $0.allSatisfy({ $0.isASCII && $0.isNumber }) ? $0 : nil
    }
    githubClientID = Self.slug(for: "DearbyGitHubClientID", in: infoDictionary, extra: "._")
    githubAppClientID = Self.slug(for: "DearbyGitHubAppClientID", in: infoDictionary, extra: "._")
    githubAppName = Self.slug(for: "DearbyGitHubAppName", in: infoDictionary, extra: "")
  }

  /// 영문 · 숫자 · `-`(와 `extra`의 글자)로만 된 비어 있지 않은 값. 모양이 틀리면 없는 것으로 본다
  private static func slug(for key: String, in infoDictionary: [String: Any], extra: String)
    -> String?
  {
    guard let value = infoDictionary[key] as? String, !value.isEmpty,
      value.allSatisfy({
        $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || extra.contains($0))
      })
    else { return nil }
    return value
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
